// In-process version of ../im-select/im-select.c for 64-bit Windows Emacs.
// SPDX-License-Identifier: GPL-3.0-or-later
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <imm.h>
#include <emacs-module.h>

#ifndef IMC_GETCONVERSIONMODE
#define IMC_GETCONVERSIONMODE 1
#define IMC_SETCONVERSIONMODE 2
#endif
#ifndef IMC_GETOPENSTATUS
#define IMC_GETOPENSTATUS 5
#define IMC_SETOPENSTATUS 6
#endif

__declspec(dllexport) int plugin_is_GPL_compatible;

struct target {
    HWND frame, ime;
    DWORD thread;
    HKL layout;
    LARGE_INTEGER start, frequency;
};

// The Lisp thread does not own the GUI's input context.  Only talk to the
// focused frame's IME, rechecking focus, ownership and layout on each send.
static int focused(const struct target *t) {
    GUITHREADINFO gui = { .cbSize = sizeof(gui) };
    DWORD pid = 0;
    return GetForegroundWindow() == t->frame &&
        GetGUIThreadInfo(0, &gui) && gui.hwndFocus == t->frame &&
        GetWindowThreadProcessId(t->frame, &pid) == t->thread &&
        pid == GetCurrentProcessId() &&
        GetWindowThreadProcessId(t->ime, NULL) == t->thread &&
        GetKeyboardLayout(t->thread) == t->layout;
}

// Share one timeout budget across the entire transition.  Never sleep or poll.
static int control(const struct target *t, WPARAM cmd, LPARAM arg) {
    LARGE_INTEGER now;
    DWORD_PTR result;
    if (!focused(t) || !QueryPerformanceCounter(&now)) return -1;
    LONGLONG ms = 16 - (now.QuadPart - t->start.QuadPart) * 1000 / t->frequency.QuadPart;
    if (ms <= 0 || !SendMessageTimeoutW(t->ime, WM_IME_CONTROL, cmd, arg,
            SMTO_ABORTIFHUNG | SMTO_BLOCK | SMTO_ERRORONEXIT, (UINT)ms, &result))
        return -1;
    return (int)result;
}

static int read_mode(const struct target *t, int *flags, int *open) {
    *open = control(t, IMC_GETOPENSTATUS, 0);
    if (*open < 0) return -1;
    *flags = control(t, IMC_GETCONVERSIONMODE, 0);
    if (*flags < 0) return -1;
    return *open && (*flags & IME_CMODE_NATIVE);
}

static emacs_value change_mode(emacs_env *env, ptrdiff_t n, emacs_value *args, void *data) {
    (void)data;
    emacs_value nil = env->intern(env, "nil");
    intmax_t id = env->extract_integer(env, args[0]);
    if (env->non_local_exit_check(env) != emacs_funcall_exit_return || id <= 0) return nil;
    struct target t = { .frame = (HWND)(uintptr_t)id };
    DWORD pid = 0;
    t.thread = GetWindowThreadProcessId(t.frame, &pid);
    if (!t.thread || pid != GetCurrentProcessId() || t.thread == GetCurrentThreadId())
        return nil;
    t.layout = GetKeyboardLayout(t.thread);
    if (PRIMARYLANGID(LOWORD(t.layout)) != LANG_CHINESE) return nil;
    t.ime = ImmGetDefaultIMEWnd(t.frame);
    if (!t.ime || !QueryPerformanceFrequency(&t.frequency) || !QueryPerformanceCounter(&t.start))
        return nil;
    int flags, open, before = read_mode(&t, &flags, &open);
    if (before < 0) return nil;
    emacs_value zh = env->intern(env, "zh"), en = env->intern(env, "en");
    if (n == 2 && env->is_not_nil(env, args[1])) {
        int want = env->eq(env, args[1], zh);
        if (!want && !env->eq(env, args[1], en)) return nil;
        if (want != before) {
            // Change one thing per transition. Wubi remembers the conversion
            // flags when closed. Only repair NATIVE if opening did not restore it.
            if (open != want && control(&t, IMC_SETOPENSTATUS, want) < 0) return nil;
            int result = read_mode(&t, &flags, &open);
            if (result < 0) return nil;
            if (result != want) {
                if (control(&t, IMC_SETCONVERSIONMODE,
                            want ? flags | IME_CMODE_NATIVE : flags & ~IME_CMODE_NATIVE) < 0)
                    return nil;
                if (read_mode(&t, &flags, &open) != want) return nil;
            }
        }
    }
    return before ? zh : en;
}

__declspec(dllexport) int emacs_module_init(struct emacs_runtime *rt) {
    if (rt->size < (ptrdiff_t)sizeof(*rt)) return 1;
    emacs_env *env = rt->get_environment(rt);
    if (env->size < (ptrdiff_t)sizeof(*env)) return 2;
    emacs_value args[] = {
        env->intern(env, "ws-ime-control"),
        env->make_function(env, 1, 2, change_mode,
            "Return the previous mode (zh or en) for focused Chinese HWND.\n"
            "Optionally set MODE to zh or en.  Return nil on mismatch or failure.\n\n"
            "(fn HWND &optional MODE)", NULL)
    };
    env->funcall(env, env->intern(env, "fset"), 2, args);
    if (env->non_local_exit_check(env) != emacs_funcall_exit_return) return 3;
    emacs_value feature = env->intern(env, "emacs-ime");
    env->funcall(env, env->intern(env, "provide"), 1, &feature);
    return env->non_local_exit_check(env) != emacs_funcall_exit_return;
}
