/*
 * Native helpers for the path tracer's per-frame snapshot (GDExtension, C).
 *
 * Class ELNativePathTrace (static methods, no instances):
 *   blend(a: PackedByteArray, b: PackedByteArray, weight: float) -> PackedByteArray
 *     Two morph frames of float32 xyz positions blended as Vector3.lerp does,
 *     per component: a + weight * (b - a), in single precision. Returns the
 *     blended positions as float32 xyz bytes, or an empty array when the
 *     inputs differ in size or are not whole positions.
 *
 * The GDScript in ELPathTracing stays the reference and the fallback where
 * the library is missing (tools/path_tracing_native_check.gd compares both).
 */
#include <stdint.h>
#include <string.h>

#include "include/gdextension_interface.h"

#if defined(_WIN32)
#define EL_EXPORT __declspec(dllexport)
#else
#define EL_EXPORT __attribute__((visibility("default")))
#endif

static GDExtensionInterfaceGetProcAddress get_proc;
static GDExtensionClassLibraryPtr library;

static GDExtensionInterfaceVariantGetType variant_get_type;
static GDExtensionInterfacePackedByteArrayOperatorIndex pba_index;
static GDExtensionInterfacePackedByteArrayOperatorIndexConst pba_index_const;
static GDExtensionInterfaceStringNameNewWithLatin1Chars string_name_new;
static GDExtensionInterfaceStringNewWithLatin1Chars string_new;
static GDExtensionInterfaceClassdbRegisterExtensionClass6 register_class;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod register_method;
static GDExtensionInterfaceClassdbUnregisterExtensionClass unregister_class;
static GDExtensionPtrConstructor pba_new;
static GDExtensionPtrDestructor pba_free, string_name_free, string_free;
static GDExtensionPtrBuiltInMethod pba_size, pba_resize;
static GDExtensionTypeFromVariantConstructorFunc float_from_variant, pba_from_variant;
static GDExtensionVariantFromTypeConstructorFunc variant_from_pba;

/* Opaque storage for builtin types (64-bit builds: PackedByteArray 16 bytes,
 * StringName and String 8). */
typedef struct { _Alignas(8) uint8_t data[16]; } PackedBytes;
typedef struct { _Alignas(8) uint8_t data[8]; } Name;
typedef struct { _Alignas(8) uint8_t data[8]; } Text;

static int64_t bytes_size(const PackedBytes *b) {
	int64_t n = 0;
	pba_size((GDExtensionTypePtr)b, NULL, &n, 0);
	return n;
}

/* Builds `out` (uninitialised) as the blend of `a` and `b`. */
static void native_blend(const PackedBytes *a, const PackedBytes *b, double weight, PackedBytes *out) {
	pba_new(out, NULL);
	int64_t n = bytes_size(a);
	if (n <= 0 || n != bytes_size(b) || n % 12 != 0) return;
	const GDExtensionConstTypePtr resize_args[1] = { &n };
	int64_t err = 0;
	pba_resize(out, resize_args, &err, 1);
	if (err != 0) return;
	const float *from = (const float *)pba_index_const((GDExtensionConstTypePtr)a, 0);
	const float *to = (const float *)pba_index_const((GDExtensionConstTypePtr)b, 0);
	float *result = (float *)pba_index(out, 0);
	if (!from || !to || !result) return;
	const float w = (float)weight;
	const int64_t count = n / 4;
	for (int64_t i = 0; i < count; i++) result[i] = from[i] + w * (to[i] - from[i]);
}

/* Calls: ptrcall passes the values themselves, call passes Variants. */
enum { M_BLEND, M_COUNT };

static const GDExtensionVariantType ARGS[M_COUNT][3] = {
	{ GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, GDEXTENSION_VARIANT_TYPE_FLOAT },
};
static const int ARG_COUNT[M_COUNT] = { 3 };

static void ptrcall(void *method, GDExtensionClassInstancePtr instance, const GDExtensionConstTypePtr *args, GDExtensionTypePtr ret) {
	(void)instance;
	switch ((intptr_t)method) {
	case M_BLEND:
		/* `ret` holds a constructed PackedByteArray: replace it. */
		pba_free(ret);
		native_blend((const PackedBytes *)args[0], (const PackedBytes *)args[1], *(const double *)args[2], (PackedBytes *)ret);
		break;
	}
}

static void call(void *method, GDExtensionClassInstancePtr instance, const GDExtensionConstVariantPtr *args, GDExtensionInt count, GDExtensionVariantPtr ret, GDExtensionCallError *error) {
	(void)instance;
	int m = (int)(intptr_t)method;
	error->error = GDEXTENSION_CALL_OK;
	if (count < ARG_COUNT[m]) {
		error->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS;
		error->expected = ARG_COUNT[m];
		return;
	}
	if (count > ARG_COUNT[m]) {
		error->error = GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
		error->expected = ARG_COUNT[m];
		return;
	}
	for (int i = 0; i < ARG_COUNT[m]; i++) {
		if (variant_get_type(args[i]) != ARGS[m][i]) {
			error->error = GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;
			error->argument = i;
			error->expected = ARGS[m][i];
			return;
		}
	}
	if (m == M_BLEND) {
		PackedBytes a, b, out;
		double weight = 0.0;
		pba_from_variant(&a, (GDExtensionVariantPtr)args[0]);
		pba_from_variant(&b, (GDExtensionVariantPtr)args[1]);
		float_from_variant(&weight, (GDExtensionVariantPtr)args[2]);
		native_blend(&a, &b, weight, &out);
		variant_from_pba(ret, &out);
		pba_free(&out);
		pba_free(&a);
		pba_free(&b);
	}
}

static Name class_name, parent_name, empty_name;
static Text empty_text;

static GDExtensionPropertyInfo info(GDExtensionVariantType type, Name *name) {
	GDExtensionPropertyInfo p;
	p.type = type;
	p.name = name;
	p.class_name = &empty_name;
	p.hint = 0;
	p.hint_string = &empty_text;
	p.usage = 6; /* PROPERTY_USAGE_DEFAULT */
	return p;
}

static GDExtensionClassMethodArgumentMetadata metadata(GDExtensionVariantType type) {
	if (type == GDEXTENSION_VARIANT_TYPE_INT) return GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64;
	if (type == GDEXTENSION_VARIANT_TYPE_FLOAT) return GDEXTENSION_METHOD_ARGUMENT_METADATA_REAL_IS_DOUBLE;
	return GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
}

static void add_method(int m, const char *name, const char *const arg_names[3], GDExtensionVariantType ret) {
	Name method, names[3];
	string_name_new(&method, name, 0);
	GDExtensionPropertyInfo args[3];
	GDExtensionClassMethodArgumentMetadata meta[3];
	for (int i = 0; i < 3; i++) {
		string_name_new(&names[i], i < ARG_COUNT[m] ? arg_names[i] : "", 0);
		args[i] = info(ARGS[m][i], &names[i]);
		meta[i] = metadata(ARGS[m][i]);
	}
	GDExtensionPropertyInfo ret_info = info(ret, &empty_name);
	GDExtensionClassMethodInfo mi;
	memset(&mi, 0, sizeof(mi));
	mi.name = &method;
	mi.method_userdata = (void *)(intptr_t)m;
	mi.call_func = call;
	mi.ptrcall_func = ptrcall;
	mi.method_flags = GDEXTENSION_METHOD_FLAG_STATIC;
	mi.has_return_value = 1;
	mi.return_value_info = &ret_info;
	mi.return_value_metadata = metadata(ret);
	mi.argument_count = (uint32_t)ARG_COUNT[m];
	mi.arguments_info = args;
	mi.arguments_metadata = meta;
	register_method(library, &class_name, &mi);
	string_name_free(&method);
	for (int i = 0; i < 3; i++) string_name_free(&names[i]);
}

static void free_instance(void *userdata, GDExtensionClassInstancePtr instance) {
	(void)userdata;
	(void)instance;
}

static void initialize(void *userdata, GDExtensionInitializationLevel level) {
	(void)userdata;
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	string_name_new(&class_name, "ELNativePathTrace", 0);
	string_name_new(&parent_name, "Object", 0);
	string_name_new(&empty_name, "", 0);
	string_new(&empty_text, "");
	GDExtensionClassCreationInfo6 ci;
	memset(&ci, 0, sizeof(ci));
	ci.is_abstract = 1;
	ci.is_exposed = 1;
	ci.free_instance_func = free_instance;
	register_class(library, &class_name, &parent_name, &ci);
	static const char *const blend_args[3] = { "a", "b", "weight" };
	add_method(M_BLEND, "blend", blend_args, GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
}

static void deinitialize(void *userdata, GDExtensionInitializationLevel level) {
	(void)userdata;
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	unregister_class(library, &class_name);
	string_name_free(&class_name);
	string_name_free(&parent_name);
	string_name_free(&empty_name);
	string_free(&empty_text);
}

#define LOAD(var, type, name) var = (type)get_proc(name); if (!var) return 0

EL_EXPORT GDExtensionBool el_path_trace_init(GDExtensionInterfaceGetProcAddress p_get_proc_address, GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	get_proc = p_get_proc_address;
	library = p_library;
	LOAD(variant_get_type, GDExtensionInterfaceVariantGetType, "variant_get_type");
	LOAD(pba_index, GDExtensionInterfacePackedByteArrayOperatorIndex, "packed_byte_array_operator_index");
	LOAD(pba_index_const, GDExtensionInterfacePackedByteArrayOperatorIndexConst, "packed_byte_array_operator_index_const");
	LOAD(string_name_new, GDExtensionInterfaceStringNameNewWithLatin1Chars, "string_name_new_with_latin1_chars");
	LOAD(string_new, GDExtensionInterfaceStringNewWithLatin1Chars, "string_new_with_latin1_chars");
	LOAD(register_class, GDExtensionInterfaceClassdbRegisterExtensionClass6, "classdb_register_extension_class6");
	LOAD(register_method, GDExtensionInterfaceClassdbRegisterExtensionClassMethod, "classdb_register_extension_class_method");
	LOAD(unregister_class, GDExtensionInterfaceClassdbUnregisterExtensionClass, "classdb_unregister_extension_class");
	GDExtensionInterfaceVariantGetPtrConstructor get_constructor;
	GDExtensionInterfaceVariantGetPtrDestructor get_destructor;
	GDExtensionInterfaceVariantGetPtrBuiltinMethod get_method;
	GDExtensionInterfaceGetVariantToTypeConstructor get_to_type;
	GDExtensionInterfaceGetVariantFromTypeConstructor get_from_type;
	LOAD(get_constructor, GDExtensionInterfaceVariantGetPtrConstructor, "variant_get_ptr_constructor");
	LOAD(get_destructor, GDExtensionInterfaceVariantGetPtrDestructor, "variant_get_ptr_destructor");
	LOAD(get_method, GDExtensionInterfaceVariantGetPtrBuiltinMethod, "variant_get_ptr_builtin_method");
	LOAD(get_to_type, GDExtensionInterfaceGetVariantToTypeConstructor, "get_variant_to_type_constructor");
	LOAD(get_from_type, GDExtensionInterfaceGetVariantFromTypeConstructor, "get_variant_from_type_constructor");
	pba_new = get_constructor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, 0);
	pba_free = get_destructor(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
	string_name_free = get_destructor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
	string_free = get_destructor(GDEXTENSION_VARIANT_TYPE_STRING);
	Name size_name, resize_name;
	string_name_new(&size_name, "size", 0);
	string_name_new(&resize_name, "resize", 0);
	pba_size = get_method(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, &size_name, 3173160232);
	pba_resize = get_method(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY, &resize_name, 848867239);
	string_name_free(&size_name);
	string_name_free(&resize_name);
	float_from_variant = get_to_type(GDEXTENSION_VARIANT_TYPE_FLOAT);
	pba_from_variant = get_to_type(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
	variant_from_pba = get_from_type(GDEXTENSION_VARIANT_TYPE_PACKED_BYTE_ARRAY);
	if (!pba_new || !pba_free || !string_name_free || !string_free || !pba_size || !pba_resize
			|| !float_from_variant || !pba_from_variant || !variant_from_pba)
		return 0;
	r_initialization->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	r_initialization->userdata = NULL;
	r_initialization->initialize = initialize;
	r_initialization->deinitialize = deinitialize;
	return 1;
}
