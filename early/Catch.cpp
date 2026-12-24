#include <jni.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <unwind.h>

static int logFile = -1;

static void put(const char* text)
{
    write(logFile, text, strlen(text));
    write(logFile, "\n", 1);
}

static _Unwind_Reason_Code frame(struct _Unwind_Context* context, void* data)
{
    int* depth = static_cast<int*>(data);
    const uintptr_t pc = _Unwind_GetIP(context);
    Dl_info info;
    if (pc && dladdr(reinterpret_cast<void*>(pc), &info) && info.dli_fname)
    {
        const char* name = strrchr(info.dli_fname, '/');
        char line[320];
        snprintf(line, sizeof(line), "#%d %s+0x%llx %.160s", *depth, name ? name + 1 : info.dli_fname,
            static_cast<unsigned long long>(pc - reinterpret_cast<uintptr_t>(info.dli_fbase)),
            info.dli_sname ? info.dli_sname : "");
        put(line);
    }
    return ++*depth < 32 ? _URC_NO_REASON : _URC_END_OF_STACK;
}

static void crashed(int number)
{
    char line[64];
    snprintf(line, sizeof(line), "CRASH signal %d", number);
    put(line);
    int depth = 0;
    _Unwind_Backtrace(frame, &depth);
    signal(number, SIG_DFL);
    raise(number);
}

extern "C" JNIEXPORT void JNICALL
Java_com_better16_client_MainActivity_nativeCatch(JNIEnv* env, jclass, jstring log)
{
    const char* path = env->GetStringUTFChars(log, NULL);
    logFile = open(path, O_WRONLY | O_CREAT | O_APPEND, 0644);
    env->ReleaseStringUTFChars(log, path);

    const int signals[] = { SIGSEGV, SIGABRT, SIGBUS, SIGILL, SIGFPE, SIGTRAP };
    for (size_t i = 0; i < sizeof(signals) / sizeof(signals[0]); ++i)
        signal(signals[i], crashed);
}
