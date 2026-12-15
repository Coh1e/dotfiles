// Windows desktop timing for the Emacs wheel animation.
// SPDX-License-Identifier: GPL-3.0-or-later
#define _WIN32_WINNT 0x0A00
#include <windows.h>
#include <dwmapi.h>
#include <emacs-module.h>

__declspec(dllexport) int plugin_is_GPL_compatible;

// Emacs calls these on its main thread. A single animation owns the request.
static int active;

static emacs_value precision(emacs_env *env, ptrdiff_t n, emacs_value *args, void *data)
{
    (void)n;
    (void)data;
    int enable = env->is_not_nil(env, args[0]);
    if (enable && !active)
        active = timeBeginPeriod(1) == TIMERR_NOERROR;
    else if (!enable && active && timeEndPeriod(1) == TIMERR_NOERROR)
        active = 0;
    return env->intern(env, active ? "t" : "nil");
}

static emacs_value delay(emacs_env *env, ptrdiff_t n, emacs_value *args, void *data)
{
    (void)n;
    (void)args;
    (void)data;
    DWM_TIMING_INFO info = { .cbSize = sizeof(info) };
    LARGE_INTEGER now, frequency;
    if (!active || FAILED(DwmGetCompositionTimingInfo(NULL, &info)) ||
        !QueryPerformanceFrequency(&frequency) || !QueryPerformanceCounter(&now) ||
        !info.qpcRefreshPeriod || frequency.QuadPart <= 0)
        return env->intern(env, "nil");

    LONGLONG ticks = (LONGLONG)info.qpcRefreshPeriod;
    if (ticks < frequency.QuadPart / 500 || ticks > frequency.QuadPart / 24)
        return env->intern(env, "nil");
    LONGLONG phase = (now.QuadPart - (LONGLONG)info.qpcVBlank) % ticks;
    if (phase < 0)
        phase += ticks;
    LONGLONG period = ticks * 1000000 / frequency.QuadPart;
    // Start early in the cycle, leaving time for GDI and composition.
    // Avoid scheduling a second update while the current one is painting.
    LONGLONG wait = (period + 1500 - phase * 1000000 / frequency.QuadPart) % period;
    if (wait < 1900)
        wait += period;
    return env->make_integer(env, wait);
}

__declspec(dllexport) int emacs_module_init(struct emacs_runtime *runtime)
{
    if (runtime->size < (ptrdiff_t)sizeof(*runtime))
        return 1;
    emacs_env *env = runtime->get_environment(runtime);
    if (env->size < (ptrdiff_t)sizeof(*env))
        return 2;
    emacs_value fn = env->intern(env, "fset");
    emacs_value pair[] = {
        env->intern(env, "ws-frame-precision"),
        env->make_function(env, 1, 1, precision,
                           "Request or release 1 ms timing. Return current state.", NULL)
    };
    env->funcall(env, fn, 2, pair);
    if (env->non_local_exit_check(env) != emacs_funcall_exit_return)
        return 3;
    pair[0] = env->intern(env, "ws-frame-delay");
    pair[1] = env->make_function(env, 0, 0, delay,
                                 "Return microseconds to the next update or nil.", NULL);
    env->funcall(env, fn, 2, pair);
    return env->non_local_exit_check(env) != emacs_funcall_exit_return;
}
