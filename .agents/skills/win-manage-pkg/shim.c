#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdio.h>
#include <wchar.h>

#ifndef ADD_PKG_TARGET
#error Define ADD_PKG_TARGET as a wide string relative to this exe
#endif

/* Keep an identifiable target in the binary for directory scans. */
#define SHIM_MARKER L"add-pkg:v1:"
static const WCHAR record[] = SHIM_MARKER ADD_PKG_TARGET;
/* Close the executable quote, then prepend any fixed, build-time arguments. */
static const WCHAR after_exe[] = L"\""
#ifdef ADD_PKG_ARGS
    L" " ADD_PKG_ARGS
#endif
    ;
static WCHAR path[32768], target[32768], command[32768];

static BOOL WINAPI on_control(DWORD event) {
    /* Console events also reach the child. Wait for its actual exit code. */
    return event == CTRL_C_EVENT || event == CTRL_BREAK_EVENT;
}

static int failure(const char *what, DWORD code) {
    fprintf(stderr, "win-manage-pkg: %s (Windows error %lu)\n", what, (unsigned long)code);
    return 126;
}

int main(void) {
    STARTUPINFOW si = {0};
    PROCESS_INFORMATION child;
    DWORD code, n;
    WCHAR *base, *tail;
    const WCHAR *relative = record + (sizeof(SHIM_MARKER) / sizeof(WCHAR) - 1);
    int quoted = 0;

    n = GetModuleFileNameW(NULL, path, 32768);
    if (!n || n >= 32768) return failure("shim path", GetLastError());
    base = wcsrchr(path, L'\\');
    if (!base || (size_t)(base + 1 - path) + wcslen(relative) >= 32768)
        return failure("target path", ERROR_FILENAME_EXCED_RANGE);
    wcscpy(base + 1, relative);
    n = GetFullPathNameW(path, 32768, target, NULL);
    if (!n || n >= 32768) return failure("target path", GetLastError());

#ifdef ADD_PKG_CONFIG_VAR
    /* A caller's explicit override takes precedence. Only this process and
       its child see the default; the parent shell is untouched. */
    if (!GetEnvironmentVariableW(ADD_PKG_CONFIG_VAR, NULL, 0)) {
        const WCHAR *suffix = L"\\" ADD_PKG_CONFIG_DIR;
#ifdef ADD_PKG_USE_CACHE
        DWORD len = GetEnvironmentVariableW(L"XDG_CACHE_HOME", path, 32768);
        const WCHAR *fallback = L"\\" L".cache" L"\\" ADD_PKG_CONFIG_DIR;
#else
        DWORD len = GetEnvironmentVariableW(L"XDG_CONFIG_HOME", path, 32768);
        const WCHAR *fallback = L"\\" L".config" L"\\" ADD_PKG_CONFIG_DIR;
#endif
        if (!len) {
            len = GetEnvironmentVariableW(L"USERPROFILE", path, 32768);
            suffix = fallback;
        }
        if (!len || len + wcslen(suffix) >= 32768)
            return failure("config directory", ERROR_BAD_PATHNAME);
        while (len && (path[len - 1] == L'\\' || path[len - 1] == L'/')) --len;
        wcscpy(path + len, suffix);
        if (!SetEnvironmentVariableW(ADD_PKG_CONFIG_VAR, path))
            return failure("config variable", GetLastError());
    }
#endif

    /* Preserve the caller's quoting and empty arguments verbatim. */
    tail = GetCommandLineW();
    while (*tail) {
        if (*tail == L'"') quoted = !quoted;
        if (!quoted && (*tail == L' ' || *tail == L'\t')) break;
        ++tail;
    }
    const size_t prefix = 1 + n + wcslen(after_exe);
    if (prefix + wcslen(tail) >= 32768)
        return failure("command too long", ERROR_FILENAME_EXCED_RANGE);
    command[0] = L'"';
    wcscpy(command + 1, target);
    wcscpy(command + n + 1, after_exe);
    wcscpy(command + prefix, tail);
    si.cb = sizeof(si);
    SetConsoleCtrlHandler(on_control, TRUE);
    if (!CreateProcessW(target, command, NULL, NULL, TRUE, 0, NULL, NULL, &si, &child))
        return failure("cannot start target", GetLastError());
    CloseHandle(child.hThread);
    if (WaitForSingleObject(child.hProcess, INFINITE) != WAIT_OBJECT_0 ||
        !GetExitCodeProcess(child.hProcess, &code)) {
        DWORD error = GetLastError();
        CloseHandle(child.hProcess);
        return failure("child status", error);
    }
    CloseHandle(child.hProcess);
    ExitProcess(code);
    return 0;
}
