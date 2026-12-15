// A single command for Explorer (GUI) and Windows terminal shells (console).
// SPDX-License-Identifier: GPL-3.0-or-later
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <wchar.h>
#include <stdbool.h>

#define CAP 32768
static wchar_t path[CAP], target[CAP], command[CAP];
static size_t used;

static void fail(const wchar_t *what, DWORD code)
{
    wchar_t msg[256];
    swprintf(msg, 256, L"emacs: %ls (%lu)", what, (unsigned long)code);
#ifdef WS_EXPLORER
    MessageBoxW(NULL, msg, L"Emacs", MB_OK | MB_ICONERROR);
#else
    fwprintf(stderr, L"%ls\n", msg);
#endif
    ExitProcess(code ? code : 1);
}

static void append(const wchar_t *s)
{
    size_t len = wcslen(s);
    if (len >= CAP - used)
        fail(L"command too long", ERROR_FILENAME_EXCED_RANGE);
    wmemcpy(command + used, s, len + 1);
    used += len;
}

// The executable and absolute Windows file names cannot contain double
// quotes. Convert path separators so a final backslash cannot escape a quote.
static void add_file(wchar_t *arg)
{
    if (!*arg || wcschr(arg, L'"'))
        fail(L"invalid file name", ERROR_INVALID_NAME);
    DWORD len = GetFullPathNameW(arg, CAP, path, NULL);
    if (!len || len >= CAP)
        fail(L"cannot resolve file name", GetLastError());
    for (wchar_t *p = path; *p; ++p)
        if (*p == L'\\') *p = L'/';
    append(L" \"");
    append(path);
    append(L"\"");
}

static bool digits(const wchar_t *s, const wchar_t *end)
{
    if (s == end) return false;
    for (; s < end; ++s)
        if (*s < L'0' || *s > L'9') return false;
    return true;
}

// Strip only a terminal :LINE or :LINE:COLUMN, never the drive colon.
static void add_target(wchar_t *arg)
{
    wchar_t *start = arg;
    if (arg[0] && arg[1] == L':' &&
        ((arg[0] >= L'A' && arg[0] <= L'Z') || (arg[0] >= L'a' && arg[0] <= L'z')))
        start += 2;
    wchar_t *colon = wcsrchr(start, L':');
    if (colon && colon > start && digits(colon + 1, arg + wcslen(arg))) {
        wchar_t *p = colon;
        while (p > start && p[-1] >= L'0' && p[-1] <= L'9') --p;
        if (p < colon && p > start + 1 && p[-1] == L':') colon = p - 1;
        append(L" +");
        append(colon + 1);
        *colon = 0;
    }
    add_file(arg);
}

static void program(const wchar_t *name)
{
    DWORD n = GetModuleFileNameW(NULL, path, CAP);
    if (!n || n >= CAP) fail(L"launcher path", GetLastError());
    wchar_t *base = wcsrchr(path, L'\\');
    if (!base || n + 64 >= CAP) fail(L"launcher path", ERROR_BAD_PATHNAME);
    wcscpy(base + 1, L"../opt/emacs/bin/");
    wcscat(path, name);
    n = GetFullPathNameW(path, CAP, target, NULL);
    if (!n || n >= CAP) fail(L"Emacs installation path", GetLastError());
    append(L"\"");
    append(target);
    append(L"\"");
}

static void native_arguments(void)
{
    // Keep quoting, empty arguments and Elisp strings exactly as supplied.
    const wchar_t *tail = GetCommandLineW();
    bool quoted = false;
    while (*tail) {
        if (*tail == L'"') quoted = !quoted;
        if (!quoted && (*tail == L' ' || *tail == L'\t')) break;
        ++tail;
    }
    append(tail);
}

static BOOL WINAPI on_control(DWORD event)
{
    return event == CTRL_C_EVENT || event == CTRL_BREAK_EVENT;
}

int wmain(int argc, wchar_t **argv)
{
    bool wait = false, fresh = false, native = false;
    int i = 1;
    for (; i < argc; ++i) {
        const wchar_t *a = argv[i];
        if (!wcscmp(a, L"--")) { ++i; break; }
        if (!wcscmp(a, L"-n") || !wcscmp(a, L"--new-window")) fresh = true;
        else if (!wcscmp(a, L"-w") || !wcscmp(a, L"--wait")) wait = true;
        else {
            native = a[0] == L'-' || (a[0] == L'+' && a[1] >= L'0' && a[1] <= L'9');
            break;
        }
    }
    if (native) {
        program(L"emacs.exe");
        native_arguments();
    } else {
#ifdef WS_EXPLORER
        program(L"emacsclientw.exe");
#else
        program(L"emacsclient.exe");
#endif
        // Client switches differ from our CLI. A waiting client owns a frame.
        append(L" --alternate-editor= --quiet");
        append(fresh || wait ? L" -c" : L" -r");
        if (!wait) append(L" -n");
        if (i == argc) {
            wchar_t current[] = L".";
            add_file(current);
        }
        for (; i < argc; ++i) add_target(argv[i]);
        // A TERM inherited from a tool can force an unavailable text display.
        SetEnvironmentVariableW(L"TERM", NULL);
    }

    STARTUPINFOW si = {0};
    PROCESS_INFORMATION child;
    si.cb = sizeof(si);
    DWORD flags = 0;
#ifdef WS_EXPLORER
    if (native && !AttachConsole(ATTACH_PARENT_PROCESS)) flags = CREATE_NO_WINDOW;
#endif
    SetConsoleCtrlHandler(on_control, TRUE);
    if (!CreateProcessW(target, command, NULL, NULL, TRUE, flags, NULL, NULL, &si, &child))
        fail(L"cannot start Emacs", GetLastError());
    CloseHandle(child.hThread);
    DWORD status;
    if (WaitForSingleObject(child.hProcess, INFINITE) != WAIT_OBJECT_0 ||
        !GetExitCodeProcess(child.hProcess, &status))
        fail(L"client exit status", GetLastError());
    CloseHandle(child.hProcess);
    ExitProcess(status);
}
