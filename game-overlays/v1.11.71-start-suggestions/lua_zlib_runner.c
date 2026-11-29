#include <lua.h>
#include <lauxlib.h>
#include <lualib.h>
#include <zlib.h>
#include <stdlib.h>
#include <stdio.h>
static int compress_lua(lua_State *L) {
 size_t len; const unsigned char *bytes=(const unsigned char *)luaL_checklstring(L,1,&len);
 uLongf outlen=compressBound((uLong)len); unsigned char *buf=malloc(outlen);
 if(!buf)return luaL_error(L,"out of memory");
 int rc=compress2(buf,&outlen,bytes,(uLong)len,Z_DEFAULT_COMPRESSION);
 if(rc!=Z_OK){free(buf);return luaL_error(L,"compress error %d",rc);}
 lua_pushlstring(L,(const char*)buf,outlen);free(buf);return 1;
}
static int decompress_lua(lua_State *L) {
 size_t len;const unsigned char *bytes=(const unsigned char*)luaL_checklstring(L,1,&len);
 for(uLongf cap=256;cap<=16*1024*1024;cap*=2){
  uLongf n=cap; unsigned char *buf=malloc(cap);if(!buf)return luaL_error(L,"out of memory");
  int rc=uncompress(buf,&n,bytes,len);
  if(rc==Z_OK){lua_pushlstring(L,(const char*)buf,n);free(buf);return 1;}
  free(buf);if(rc!=Z_BUF_ERROR)return luaL_error(L,"decompress error %d",rc);
 }return luaL_error(L,"decompress fixture limit");
}
int main(int argc,char **argv){
 if(argc!=3)return 2;lua_State* L=luaL_newstate();if(!L)return 3;luaL_openlibs(L);
 lua_newtable(L);lua_pushcfunction(L,compress_lua);lua_setfield(L,-2,"compress");lua_pushcfunction(L,decompress_lua);lua_setfield(L,-2,"decompress");lua_setglobal(L,"zlib");
 lua_newtable(L);lua_pushstring(L,argv[1]);lua_rawseti(L,-2,0);lua_pushstring(L,argv[2]);lua_rawseti(L,-2,1);lua_setglobal(L,"arg");
 int r=luaL_dofile(L,argv[1]);if(r)fprintf(stderr,"%s\n",lua_tostring(L,-1));
 lua_close(L);return r?1:0;
}
