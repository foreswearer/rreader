// Lets the Blood side ask the Activity for something: a file, or a change of status bar.
#include <android/log.h>
#include <jni.h>
#include <stddef.h>
#include <string.h>
#include <stdint.h>

static JavaVM *g_vm;
static jclass g_activity;
static jmethodID g_ask;
static char g_home[4096];  // the app's private folder

// Called from JNI_OnLoad, while the app's own class loader is current.
int32_t rreader_phone_load(uint64_t vm) {
    g_vm = (JavaVM *)(uintptr_t)vm;
    JNIEnv *env = NULL;
    if ((*g_vm)->GetEnv(g_vm, (void **)&env, JNI_VERSION_1_6) != JNI_OK) return 0;
    jclass c = (*env)->FindClass(env, "io/github/foreswearer/rreader/MainActivity");
    if (!c) return 0;
    g_activity = (*env)->NewGlobalRef(env, c);
    (*env)->DeleteLocalRef(env, c);
    g_ask = (*env)->GetStaticMethodID(env, g_activity, "ask", "(II)V");
    jfieldID f = g_ask ? (*env)->GetStaticFieldID(env, g_activity, "home", "Ljava/lang/String;") : NULL;
    jstring home = f ? (jstring)(*env)->GetStaticObjectField(env, g_activity, f) : NULL;
    if (!home || (size_t)(*env)->GetStringUTFLength(env, home) >= sizeof g_home) return 0;
    (*env)->GetStringUTFRegion(env, home, 0, (*env)->GetStringLength(env, home), g_home);
    return 1;
}

// Runs on BloodView's render thread, which the host has already attached to the VM.
void rreader_phone_ask(int32_t what, int32_t value) {
    if (!g_vm || !g_ask) return;
    JNIEnv *env = NULL;
    if ((*g_vm)->GetEnv(g_vm, (void **)&env, JNI_VERSION_1_6) != JNI_OK) return;
    (*env)->CallStaticVoidMethod(env, g_activity, g_ask, what, value);
    if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
}

void rreader_phone_log(const uint8_t *text, size_t len) {
    __android_log_print(ANDROID_LOG_WARN, "rreader", "%.*s", (int)(len < 4000 ? len : 4000), (const char *)text);
}

uint64_t rreader_phone_home(uint8_t *out, size_t room) {
    size_t n = strlen(g_home);
    if (n > room) return 0;
    memcpy(out, g_home, n);
    return n;
}
