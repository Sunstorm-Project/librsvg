#include <librsvg/rsvg.h>
#include <librsvg/rsvg-cairo.h>
#include <librsvg/librsvg-features.h>
#include <stdio.h>
#include <string.h>
int main(void) {
    const char *data="<svg xmlns='http://www.w3.org/2000/svg' width='30' height='20'><rect fill='#227744' width='30' height='20'/></svg>";
    printf("Legacy client: %s (%u.%u.%u)\n",librsvg_version,librsvg_major_version,librsvg_minor_version,librsvg_micro_version);
    fflush(stdout);
    GError *err=NULL;
    RsvgHandle *h=rsvg_handle_new_from_data((const guint8*)data,strlen(data),&err);
    if(!h) return 1;
    RsvgDimensionData d;
    rsvg_handle_get_dimensions(h,&d);
    if(d.width!=30 || d.height!=20) return 2;
    GdkPixbuf *pb=rsvg_handle_get_pixbuf(h);
    if(!pb || gdk_pixbuf_get_width(pb)!=30 || gdk_pixbuf_get_height(pb)!=20) return 3;
    const guchar *p=gdk_pixbuf_get_pixels(pb);
    if(p[0]!=0x22 || p[1]!=0x77 || p[2]!=0x44) return 4;
    cairo_surface_t *s=cairo_image_surface_create(CAIRO_FORMAT_ARGB32,30,20);
    cairo_t *cr=cairo_create(s);
    if(!rsvg_handle_render_cairo(h,cr)) return 5;
    cairo_surface_flush(s);
    if(*(guint32*)cairo_image_surface_get_data(s)!=0xff227744u) return 6;
    g_object_unref(pb);g_object_unref(h);cairo_destroy(cr);cairo_surface_destroy(s);
    puts("PASS: legacy dimensions, Pixbuf and Cairo colors");
    return 0;
}
