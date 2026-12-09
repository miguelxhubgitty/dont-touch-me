#include "gdextension_interface.h"

#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>

#ifdef _WIN32
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#define EXPORT __declspec(dllexport)
#else
#include <errno.h>
#include <fcntl.h>
#include <sys/file.h>
#include <unistd.h>
#define EXPORT __attribute__((visibility("default")))
#endif

/* Godot String and StringName each use one pointer of storage on our desktop targets. */
typedef void *GodotString;
enum { LOCK_ERROR = -1, LOCK_BUSY = -2 };

static GDExtensionInterfaceGetProcAddress api;
static GDExtensionClassLibraryPtr library;
static GodotString class_name;

#define PROC(type, name) ((GDExtensionInterface##type)api(#name))

static int64_t acquire_file(GDExtensionConstStringPtr path) {
#ifdef _WIN32
    GDExtensionInterfaceStringToWideChars read_path = PROC(StringToWideChars, string_to_wide_chars);
    GDExtensionInt length = read_path(path, NULL, 0);
    wchar_t *name = calloc((size_t)length + 1, sizeof(wchar_t));
    if (!name) return LOCK_ERROR;
    read_path(path, name, length);
    HANDLE file = CreateFileW(name, GENERIC_READ | GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE,
                              NULL, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    free(name);
    if (file == INVALID_HANDLE_VALUE) return LOCK_ERROR;
    OVERLAPPED range = {0};
    if (LockFileEx(file, LOCKFILE_EXCLUSIVE_LOCK | LOCKFILE_FAIL_IMMEDIATELY, 0, 1, 0, &range)) {
        return (int64_t)(intptr_t)file;
    }
    DWORD failure = GetLastError();
    CloseHandle(file);
    return failure == ERROR_LOCK_VIOLATION ? LOCK_BUSY : LOCK_ERROR;
#else
    GDExtensionInterfaceStringToUtf8Chars read_path = PROC(StringToUtf8Chars, string_to_utf8_chars);
    GDExtensionInt length = read_path(path, NULL, 0);
    char *name = calloc((size_t)length + 1, 1);
    if (!name) return LOCK_ERROR;
    read_path(path, name, length);
    int file = open(name, O_RDWR | O_CREAT | O_CLOEXEC, 0600);
    free(name);
    if (file < 0) return LOCK_ERROR;
    if (flock(file, LOCK_EX | LOCK_NB) == 0) return file;
    int failure = errno;
    close(file);
    return failure == EWOULDBLOCK ? LOCK_BUSY : LOCK_ERROR;
#endif
}

static bool check_argument(const GDExtensionConstVariantPtr *args, GDExtensionInt count,
                           GDExtensionVariantType type, GDExtensionCallError *error) {
    if (count != 1) {
        error->error = count < 1 ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
        error->expected = 1;
        return false;
    }
    if (PROC(VariantGetType, variant_get_type)(args[0]) != type) {
        error->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
        error->argument = 0;
        error->expected = type;
        return false;
    }
    error->error = GDEXTENSION_CALL_OK;
    return true;
}

static void acquire(void *data, GDExtensionClassInstancePtr instance,
                    const GDExtensionConstVariantPtr *args, GDExtensionInt count,
                    GDExtensionVariantPtr result, GDExtensionCallError *error) {
    (void)data; (void)instance;
    if (!check_argument(args, count, GDEXTENSION_VARIANT_TYPE_STRING, error)) return;
    GodotString path;
    PROC(GetVariantToTypeConstructor, get_variant_to_type_constructor)(GDEXTENSION_VARIANT_TYPE_STRING)(&path, (void *)args[0]);
    int64_t handle = acquire_file(&path);
    PROC(VariantGetPtrDestructor, variant_get_ptr_destructor)(GDEXTENSION_VARIANT_TYPE_STRING)(&path);
    PROC(GetVariantFromTypeConstructor, get_variant_from_type_constructor)(GDEXTENSION_VARIANT_TYPE_INT)(result, &handle);
}

static void release(void *data, GDExtensionClassInstancePtr instance,
                    const GDExtensionConstVariantPtr *args, GDExtensionInt count,
                    GDExtensionVariantPtr result, GDExtensionCallError *error) {
    (void)data; (void)instance; (void)result;
    if (!check_argument(args, count, GDEXTENSION_VARIANT_TYPE_INT, error)) return;
    int64_t handle;
    PROC(GetVariantToTypeConstructor, get_variant_to_type_constructor)(GDEXTENSION_VARIANT_TYPE_INT)(&handle, (void *)args[0]);
#ifdef _WIN32
    CloseHandle((HANDLE)(intptr_t)handle);
#else
    close((int)handle);
#endif
}

static void register_method(const char *name, GDExtensionClassMethodCall call,
                            GDExtensionVariantType argument_type, GDExtensionBool returns_handle) {
    GDExtensionInterfaceStringNameNewWithLatin1Chars make_name = PROC(StringNameNewWithLatin1Chars, string_name_new_with_latin1_chars);
    GDExtensionPtrDestructor drop_name = PROC(VariantGetPtrDestructor, variant_get_ptr_destructor)(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
    GodotString method_name, empty_name, empty_hint;
    make_name(&method_name, name, false);
    make_name(&empty_name, "", false);
    PROC(StringNewWithLatin1Chars, string_new_with_latin1_chars)(&empty_hint, "");
    GDExtensionPropertyInfo argument = {argument_type, &empty_name, &empty_name, 0, &empty_hint, 6};
    GDExtensionPropertyInfo result = {GDEXTENSION_VARIANT_TYPE_INT, &empty_name, &empty_name, 0, &empty_hint, 6};
    GDExtensionClassMethodArgumentMetadata argument_metadata = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
    GDExtensionClassMethodInfo method = {
        .name = &method_name, .call_func = call, .method_flags = GDEXTENSION_METHOD_FLAG_STATIC,
        .has_return_value = returns_handle, .return_value_info = &result,
        .argument_count = 1, .arguments_info = &argument, .arguments_metadata = &argument_metadata
    };
    PROC(ClassdbRegisterExtensionClassMethod, classdb_register_extension_class_method)(library, &class_name, &method);
    drop_name(&method_name);
    drop_name(&empty_name);
    PROC(VariantGetPtrDestructor, variant_get_ptr_destructor)(GDEXTENSION_VARIANT_TYPE_STRING)(&empty_hint);
}

static void initialize(void *data, GDExtensionInitializationLevel level) {
    (void)data;
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    GDExtensionInterfaceStringNameNewWithLatin1Chars make_name = PROC(StringNameNewWithLatin1Chars, string_name_new_with_latin1_chars);
    GodotString parent;
    make_name(&class_name, "DTMProfileLock", false);
    make_name(&parent, "Object", false);
    GDExtensionClassCreationInfo6 info = {.is_abstract = true, .is_exposed = true};
    PROC(ClassdbRegisterExtensionClass6, classdb_register_extension_class6)(library, &class_name, &parent, &info);
    PROC(VariantGetPtrDestructor, variant_get_ptr_destructor)(GDEXTENSION_VARIANT_TYPE_STRING_NAME)(&parent);
    register_method("acquire", acquire, GDEXTENSION_VARIANT_TYPE_STRING, true);
    register_method("release", release, GDEXTENSION_VARIANT_TYPE_INT, false);
}

static void deinitialize(void *data, GDExtensionInitializationLevel level) {
    (void)data;
    if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
    PROC(ClassdbUnregisterExtensionClass, classdb_unregister_extension_class)(library, &class_name);
    PROC(VariantGetPtrDestructor, variant_get_ptr_destructor)(GDEXTENSION_VARIANT_TYPE_STRING_NAME)(&class_name);
}

EXPORT GDExtensionBool dtm_profile_lock_init(GDExtensionInterfaceGetProcAddress get_proc,
                                            GDExtensionClassLibraryPtr lib,
                                            GDExtensionInitialization *extension) {
    api = get_proc;
    library = lib;
    extension->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
    extension->userdata = NULL;
    extension->initialize = initialize;
    extension->deinitialize = deinitialize;
    return true;
}
