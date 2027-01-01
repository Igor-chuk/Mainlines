// MIT. Editable minimal raw GDExtension binding; replace with your own bindings as needed.
#include "gdextension_interface.h"
#include <cstdint>
#include <algorithm>
#include <cmath>
extern "C" int64_t cage_evaluate(int64_t, int64_t);
static GDExtensionInterfaceGetProcAddress get;
static GDExtensionClassLibraryPtr library;
template<class T> static T api(const char *n) { return reinterpret_cast<T>(get(n)); }
struct Name {
	void *v{};
	explicit Name(const char *n) { api<GDExtensionInterfaceStringNameNewWithLatin1Chars>("string_name_new_with_latin1_chars")(&v,n,0); }
	~Name() { api<GDExtensionInterfaceVariantGetPtrDestructor>("variant_get_ptr_destructor")(GDEXTENSION_VARIANT_TYPE_STRING_NAME)(&v); }
};
static void call(void *,void *,const GDExtensionConstVariantPtr *args,GDExtensionInt n,GDExtensionVariantPtr out,GDExtensionCallError *err) {
	if (n != 2) { err->error=n<2 ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS; err->expected=2; return; }
	int64_t a[2]{};
	for (int i=0;i<2;++i) {
		if(api<GDExtensionInterfaceVariantGetType>("variant_get_type")(args[i])!=GDEXTENSION_VARIANT_TYPE_INT) { err->error=GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT; err->argument=i; err->expected=GDEXTENSION_VARIANT_TYPE_INT; return; }
		api<GDExtensionInterfaceGetVariantToTypeConstructor>("get_variant_to_type_constructor")(GDEXTENSION_VARIANT_TYPE_INT)(&a[i],const_cast<void *>(args[i]));
	}
	int64_t result=cage_evaluate(a[0],a[1]); api<GDExtensionInterfaceVariantDestroy>("variant_destroy")(out);
	api<GDExtensionInterfaceGetVariantFromTypeConstructor>("get_variant_from_type_constructor")(GDEXTENSION_VARIANT_TYPE_INT)(out,&result);
	err->error=GDEXTENSION_CALL_OK;
}
static void ptrcall(void *,void *,const GDExtensionConstTypePtr *args,GDExtensionTypePtr out) { *static_cast<int64_t *>(out)=cage_evaluate(*static_cast<const int64_t *>(args[0]),*static_cast<const int64_t *>(args[1])); }
// Scenery-only nearest original projected sample. The packed array is
// constructed once for an immutable worker reference list; no physics state
// or actual movement query is shared. A valid index is returned and Godot
// recomputes the original output fields exactly from that selected sample.
static GDExtensionPtrBuiltInMethod scenery_size{};
static GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst scenery_data{};
static GDExtensionVariantGetInternalPtrFunc scenery_vec_ptr{}, scenery_pack_ptr{};
static int64_t scenery_index(GDExtensionConstTypePtr v,GDExtensionConstTypePtr a) {
 if(!v || !a || !scenery_size || !scenery_data)return -1;
 int64_t n=0;scenery_size(const_cast<void*>(a),nullptr,&n,0);
 if(n<5 || n%5 || n>5000000)return -1;
 // Exact pinned runtime uses single-precision Vector3 and contiguous
 // PackedFloat32Array. Bounds are obtained from the engine's own size().
 const auto *xyz=static_cast<const float*>(v);const auto *r=scenery_data(a,0);
 if(!r)return -1;
 float px=xyz[0],pz=xyz[2];double best=1.e20;int64_t idx=-1;
 for(int64_t j=0;j<n;j+=5){
  // Match Vector3 subtraction / dot / real_t multiply / length_squared.
  // Explicit scalar expressions preserve the original x+y+z order.
  float vx=px-r[j],vz=pz-r[j+1],tx=r[j+2],ty=r[j+3],tz=r[j+4];
  float along=std::clamp((vx*tx+0.f*ty)+vz*tz,-18.f,18.f);
  float dx=vx-tx*along,dy=0.f-ty*along,dz=vz-tz*along;
  float dd=(dx*dx+dy*dy)+dz*dz;
  if(double(dd)<best){best=dd;idx=j/5;}
 }
 return idx;
}
static void scenery_ptrcall(void*,void*,const GDExtensionConstTypePtr*args,GDExtensionTypePtr out){
 *static_cast<int64_t*>(out)=scenery_index(args[0],args[1]);
}
static void scenery_call(void*,void*,const GDExtensionConstVariantPtr*args,GDExtensionInt n,GDExtensionVariantPtr out,GDExtensionCallError*err){
 if(n!=2){err->error=n<2?GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS:GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;err->expected=2;return;}
 const GDExtensionVariantType types[]{GDEXTENSION_VARIANT_TYPE_VECTOR3,GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY};
 for(int i=0;i<2;++i)if(api<GDExtensionInterfaceVariantGetType>("variant_get_type")(args[i])!=types[i]){err->error=GDEXTENSION_CALL_ERROR_INVALID_ARGUMENT;err->argument=i;err->expected=types[i];return;}
 int64_t result=-1;
 if(scenery_vec_ptr && scenery_pack_ptr)result=scenery_index(scenery_vec_ptr(const_cast<void*>(args[0])),scenery_pack_ptr(const_cast<void*>(args[1])));
 api<GDExtensionInterfaceVariantDestroy>("variant_destroy")(out);
 api<GDExtensionInterfaceGetVariantFromTypeConstructor>("get_variant_from_type_constructor")(GDEXTENSION_VARIANT_TYPE_INT)(out,&result);
 err->error=GDEXTENSION_CALL_OK;
}
static void init(void *,GDExtensionInitializationLevel level) {
	if (level!=GDEXTENSION_INITIALIZATION_SCENE) return;
	Name name(CAGE_CLASS), parent("Object"), method("evaluate"), empty(""), a("a"), b("b");
	GDExtensionClassCreationInfo6 type{}; type.is_abstract=1; type.is_exposed=1; type.free_instance_func=[](void *,void *){};
	api<GDExtensionInterfaceClassdbRegisterExtensionClass6>("classdb_register_extension_class6")(library,&name.v,&parent.v,&type);
	void *empty_str{}; api<GDExtensionInterfaceStringNewWithLatin1Chars>("string_new_with_latin1_chars")(&empty_str,"");
	GDExtensionPropertyInfo ret{}; ret.type=GDEXTENSION_VARIANT_TYPE_INT; ret.name=&empty.v; ret.class_name=&empty.v; ret.hint_string=&empty_str; ret.usage=6;
	GDExtensionPropertyInfo args[]={ret,ret}; args[0].name=&a.v; args[1].name=&b.v;
	GDExtensionClassMethodArgumentMetadata meta[]={GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64,GDEXTENSION_METHOD_ARGUMENT_METADATA_INT_IS_INT64};
	GDExtensionClassMethodInfo m{}; m.name=&method.v; m.method_flags=GDEXTENSION_METHOD_FLAG_NORMAL|GDEXTENSION_METHOD_FLAG_STATIC; m.call_func=call; m.ptrcall_func=ptrcall; m.has_return_value=1; m.return_value_info=&ret; m.return_value_metadata=meta[0]; m.argument_count=2; m.arguments_info=args; m.arguments_metadata=meta;
	api<GDExtensionInterfaceClassdbRegisterExtensionClassMethod>("classdb_register_extension_class_method")(library,&name.v,&m);
 // 4.7.2 custom runtime's actual extension API dump gives size hash
 // 3173160232. Register the accelerator only when these typed interfaces
 // are available; the ordinary exact GDScript fallback remains usable.
 Name packed_size_name("size"), scenery_method("scenery_nearest_index"), position("position"), references("references");
 scenery_size=api<GDExtensionInterfaceVariantGetPtrBuiltinMethod>("variant_get_ptr_builtin_method")(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY,&packed_size_name.v,3173160232LL);
 scenery_data=api<GDExtensionInterfacePackedFloat32ArrayOperatorIndexConst>("packed_float32_array_operator_index_const");
 auto get_internal=api<GDExtensionInterfaceGetVariantGetInternalPtrFunc>("variant_get_ptr_internal_getter");
 if(get_internal){scenery_vec_ptr=get_internal(GDEXTENSION_VARIANT_TYPE_VECTOR3);scenery_pack_ptr=get_internal(GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY);}
 if(scenery_size && scenery_data && scenery_vec_ptr && scenery_pack_ptr){
  GDExtensionPropertyInfo nearest_args[]={ret,ret};nearest_args[0].name=&position.v;nearest_args[0].type=GDEXTENSION_VARIANT_TYPE_VECTOR3;nearest_args[1].name=&references.v;nearest_args[1].type=GDEXTENSION_VARIANT_TYPE_PACKED_FLOAT32_ARRAY;
  GDExtensionClassMethodArgumentMetadata nearest_meta[]={GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE,GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE};
  GDExtensionClassMethodInfo nearest=m;nearest.name=&scenery_method.v;nearest.call_func=scenery_call;nearest.ptrcall_func=scenery_ptrcall;nearest.arguments_info=nearest_args;nearest.arguments_metadata=nearest_meta;
  api<GDExtensionInterfaceClassdbRegisterExtensionClassMethod>("classdb_register_extension_class_method")(library,&name.v,&nearest);
 }
	api<GDExtensionInterfaceVariantGetPtrDestructor>("variant_get_ptr_destructor")(GDEXTENSION_VARIANT_TYPE_STRING)(&empty_str);
}
static void fini(void *,GDExtensionInitializationLevel level) {
	if(level==GDEXTENSION_INITIALIZATION_SCENE) { Name name(CAGE_CLASS); api<GDExtensionInterfaceClassdbUnregisterExtensionClass>("classdb_unregister_extension_class")(library,&name.v); }
}
#if defined(_WIN32)
#define CAGE_EXPORT __declspec(dllexport)
#else
#define CAGE_EXPORT __attribute__((visibility("default")))
#endif
extern "C" CAGE_EXPORT GDExtensionBool cage_native_init(GDExtensionInterfaceGetProcAddress proc,GDExtensionClassLibraryPtr lib,GDExtensionInitialization *info) {
	get=proc; library=lib;
	if(!get("classdb_register_extension_class6")) return 0;
	info->minimum_initialization_level=GDEXTENSION_INITIALIZATION_SCENE; info->initialize=init; info->deinitialize=fini; info->userdata=nullptr; return 1;
}
