// Windows IME mode selector. CLI inspired by https://github.com/jsfaint/im-select
#define UNICODE
#define _UNICODE
#include <windows.h>
#include <imm.h>
#include <stdio.h>
#include <string.h>
#include <wchar.h>

// These immdev.h constants are absent from some MinGW headers.
#ifndef IMC_GETCONVERSIONMODE
#define IMC_GETCONVERSIONMODE 1
#define IMC_SETCONVERSIONMODE 2
#endif
#ifndef IMC_GETOPENSTATUS
#define IMC_GETOPENSTATUS 5
#define IMC_SETOPENSTATUS 6
#endif

static HWND focus_window(void) {
    GUITHREADINFO info = { .cbSize = sizeof(info) };
    if (!GetGUIThreadInfo(0, &info)) return NULL;
    return info.hwndFocus ? info.hwndFocus : info.hwndActive;
}

static int is_code(DWORD pid) {
    HANDLE process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
    if (!process) return 0;
    WCHAR path[MAX_PATH];
    DWORD len = MAX_PATH;
    BOOL ok = QueryFullProcessImageNameW(process, 0, path, &len);
    CloseHandle(process);
    return ok && len >= 9 && !_wcsicmp(path + len - 9, L"\\Code.exe");
}

static HWND target, ime;

// A successful query can return zero. Distinguish it from a timeout.
static int control(WPARAM command, LPARAM value) {
    DWORD_PTR result;
    if (focus_window() != target ||
        !SendMessageTimeoutW(ime, WM_IME_CONTROL, command, value,
                             SMTO_ABORTIFHUNG | SMTO_BLOCK, 100, &result))
        return -1;
    return (int)result;
}

static int read_mode(int debug, int *flags) {
    int open = control(IMC_GETOPENSTATUS, 0);
    *flags = control(IMC_GETCONVERSIONMODE, 0);
    if (debug) printf("open=%d conversion=0x%x\n", open, (unsigned)*flags);
    if (open < 0 || *flags < 0) return -1;
    return open && (*flags & IME_CMODE_NATIVE);
}

int main(int argc, char **argv) {
    int code = argc > 1 && !strcmp(argv[1], "--code");
    if (code) { --argc; ++argv; }
    const char *arg = argc > 1 ? argv[1] : "";
    int debug = !strcmp(arg, "--debug");
    int zh = !strcmp(arg, "zh") || !strcmp(arg, "cn");
    int query = argc == 1 || debug;
    if (argc > 2 || (!query && !zh && strcmp(arg, "en"))) {
        int help = argc == 2 && !strcmp(arg, "--help");
        fputs("Usage: im-select [--code] [en|zh|cn|--debug|--help]\n", help ? stdout : stderr);
        return help ? 0 : 1;
    }

    target = focus_window();
    DWORD pid = 0, tid = GetWindowThreadProcessId(target, &pid);
    if (!target || !tid || (code && !is_code(pid))) {
        fputs("No matching foreground window.\n", stderr);
        return 2;
    }
    LANGID lang = LOWORD(GetKeyboardLayout(tid));
    if (debug) printf("pid=%lu lang=0x%04x\n", pid, (unsigned)lang);
    if (PRIMARYLANGID(lang) == LANG_ENGLISH) {
        if (query) puts("en");
        return zh ? 3 : 0;
    }
    ime = ImmGetDefaultIMEWnd(target);
    if (!ime || PRIMARYLANGID(lang) != LANG_CHINESE) {
        fputs("No Chinese IME for this window.\n", stderr);
        return 2;
    }
    int flags, state = read_mode(debug, &flags);
    if (state < 0) return 2;
    if (query) {
        puts(state ? "zh" : "en");
        return 0;
    }
    if (state == zh) return 0;

    // Set conversion while open. Preserve punctuation and width flags.
    if (zh && control(IMC_SETOPENSTATUS, TRUE) < 0) return 2;
    if (control(IMC_SETCONVERSIONMODE, zh ? flags | IME_CMODE_NATIVE
                                         : flags & ~IME_CMODE_NATIVE) < 0) return 2;
    if (!zh && control(IMC_SETOPENSTATUS, FALSE) < 0) return 2;
    for (int i = 0; i < 5; ++i) {
        state = read_mode(0, &flags);
        if (state < 0) return 2;
        if (state == zh) return 0;
        Sleep(10);
    }
    fputs("IME did not confirm the requested mode.\n", stderr);
    return 3;
}
