#include <librsvg/rsvg.h>
#include <stdio.h>
#include <string.h>
#include <stdint.h>
#include <pango/pangocairo.h>
static int fail(const char *what,GError *error) {
    fprintf(stderr,"FAIL: %s: %s\n",what,error ? error->message : "no diagnostic");
    return 1;
}
int main(void) {
    GError *error=NULL;
    const char *src="<svg xmlns='http://www.w3.org/2000/svg' width='64' height='64'>"
        "<rect width='64' height='64' fill='#336699'/>"
        "<circle cx='32' cy='32' r='14' fill='#cc5500'/>"
        "<text x='3' y='60' font-size='8' fill='white'>Solaris</text></svg>";
    printf("librsvg %u.%u.%u Pango %s GLib %u.%u.%u\n",rsvg_major_version,rsvg_minor_version,rsvg_micro_version,
           pango_version_string(),glib_major_version,glib_minor_version,glib_micro_version);
    fflush(stdout);
    if (rsvg_major_version!=2 || rsvg_minor_version!=63 || rsvg_micro_version!=4) return 2;
    RsvgHandle *handle=rsvg_handle_new_from_data((const guint8 *)src,strlen(src),&error);
    if (!handle) return fail("parse",error);
    cairo_surface_t *s=cairo_image_surface_create(CAIRO_FORMAT_ARGB32,64,64);
    cairo_t *cr=cairo_create(s);
    RsvgRectangle rect={0,0,64,64};
    if (!rsvg_handle_render_document(handle,cr,&rect,&error)) return fail("render",error);
    cairo_surface_flush(s);
    if (cairo_status(cr)!=CAIRO_STATUS_SUCCESS || cairo_surface_status(s)!=CAIRO_STATUS_SUCCESS) return fail("cairo",NULL);
    int stride=cairo_image_surface_get_stride(s)/4;
    const uint32_t *data=(const uint32_t *)cairo_image_surface_get_data(s);
    int text_pixels=0;
    for(int y=50;y<63;y++) for(int x=0;x<60;x++) if(data[y*stride+x]!=0xff336699u) text_pixels++;
    printf("corner %08x center %08x text pixels %d\n",data[0],data[32*stride+32],text_pixels);
    if(data[0]!=0xff336699u || data[32*stride+32]!=0xffcc5500u || text_pixels<5) return 3;
    if(cairo_surface_write_to_png(s,"result.png")!=CAIRO_STATUS_SUCCESS) return fail("PNG",NULL);
    cairo_destroy(cr); cairo_surface_destroy(s);
    g_object_unref(handle);
    handle=rsvg_handle_new_from_data((const guint8 *)"<svg>",5,&error);
    if (handle || !error) return fail("accepted malformed XML",NULL);
    g_clear_error(&error);
    puts("PASS: librsvg 2.63.4 SVG pixels, text, PNG and malformed XML rejection");
    return 0;
}
