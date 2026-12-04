/* The movies (logos, intro, campaign videos), played by us instead of Mfx.dll.

   Mfx.dll plays them with DirectShow into the game's primary surface (the game fills the video rect with a colour
   key and the black bands once, then only polls Mfx_VIDEO_IsPlaying): that graph needs the system DirectDraw and an
   Indeo 5 decoder, neither of which works here. The game's imports of Mfx_VIDEO_* (and Mfx_AVI_Play) are ours:
   Video for Windows reads the AVI (Indeo 5 through Ir50_32.dll, registered by game.c), a thread of ours writes each
   frame into the primary surface at the rect the game asked for and plays the PCM sound with waveOut, whose
   position is the clock. */
#include "dd.h"
#include <vfw.h>
#include <stdlib.h>

static struct {
    BOOL init;
    HANDLE thread;
    volatile LONG stop;         /* asked to stop (Mfx_VIDEO_Stop) */
    volatile LONG playing;      /* the thread runs */
    volatile LONG ms;           /* current time, for Mfx_VIDEO_GetCurrentTime */
    Surface *dst;
    RECT rect;
    char path[MAX_PATH];
} v;

/* ---- sound ---- */

typedef struct {
    HWAVEOUT wo;
    WAVEFORMATEX fmt;
    PAVISTREAM stream;
    LONG next, end;             /* samples (blocks) of the stream */
    WAVEHDR hdr[4];
    BYTE *buf[4];
    DWORD buf_size;
    BOOL done;                  /* everything queued */
} Sound;

static void sound_fill(Sound *s)
{
    for (int i = 0; i < 4 && !s->done; i++) {
        WAVEHDR *h = &s->hdr[i];
        if (h->dwFlags & WHDR_PREPARED) {
            if (!(h->dwFlags & WHDR_DONE)) continue;
            waveOutUnprepareHeader(s->wo, h, sizeof *h);
        }
        LONG want = s->buf_size / s->fmt.nBlockAlign, got = 0, bytes = 0;
        if (s->next + want > s->end) want = s->end - s->next;
        if (want <= 0 || AVIStreamRead(s->stream, s->next, want, s->buf[i], s->buf_size, &bytes, &got) || got <= 0) {
            s->done = TRUE;
            break;
        }
        s->next += got;
        memset(h, 0, sizeof *h);
        h->lpData = (LPSTR)s->buf[i];
        h->dwBufferLength = bytes;
        waveOutPrepareHeader(s->wo, h, sizeof *h);
        waveOutWrite(s->wo, h, sizeof *h);
    }
}

static BOOL sound_open(Sound *s, PAVISTREAM st)
{
    LONG size = sizeof s->fmt;
    memset(s, 0, sizeof *s);
    if (AVIStreamReadFormat(st, AVIStreamStart(st), &s->fmt, &size) || s->fmt.wFormatTag != WAVE_FORMAT_PCM) return FALSE;
    s->fmt.cbSize = 0;
    if (waveOutOpen(&s->wo, WAVE_MAPPER, &s->fmt, 0, 0, CALLBACK_NULL) != MMSYSERR_NOERROR) {
        s->wo = NULL;
        return FALSE;
    }
    s->stream = st;
    s->next = AVIStreamStart(st);
    s->end = AVIStreamEnd(st);
    s->buf_size = s->fmt.nAvgBytesPerSec / 4 / s->fmt.nBlockAlign * s->fmt.nBlockAlign; /* 1/4 s */
    for (int i = 0; i < 4; i++) s->buf[i] = malloc(s->buf_size);
    return TRUE;
}

/* milliseconds played, -1 when the sound is over */
static LONG sound_ms(Sound *s)
{
    MMTIME t = { TIME_SAMPLES };
    waveOutGetPosition(s->wo, &t, sizeof t);
    BOOL busy = FALSE;
    for (int i = 0; i < 4; i++) if ((s->hdr[i].dwFlags & WHDR_PREPARED) && !(s->hdr[i].dwFlags & WHDR_DONE)) busy = TRUE;
    if (s->done && !busy) return -1;
    return (LONG)((LONGLONG)t.u.sample * 1000 / s->fmt.nSamplesPerSec);
}

static void sound_close(Sound *s)
{
    if (!s->wo) return;
    waveOutReset(s->wo);
    for (int i = 0; i < 4; i++) {
        if (s->hdr[i].dwFlags & WHDR_PREPARED) waveOutUnprepareHeader(s->wo, &s->hdr[i], sizeof s->hdr[i]);
        free(s->buf[i]);
    }
    waveOutClose(s->wo);
    s->wo = NULL;
}

/* ---- pictures ---- */

/* a decoded DIB (24 or 32 bit, bottom-up) into the 16-bit RGB565 surface, scaled to the rect */
static void draw_frame(const BITMAPINFOHEADER *bi, Surface *dst, const RECT *r)
{
    int sw = bi->biWidth, sh = abs(bi->biHeight), bpp = bi->biBitCount / 8;
    if ((bpp != 3 && bpp != 4) || dst->bpp != 16) return;
    const BYTE *bits = (const BYTE *)bi + bi->biSize + bi->biClrUsed * 4;
    int stride = (sw * bpp + 3) & ~3;
    BOOL bottom_up = bi->biHeight > 0;
    int dw = r->right - r->left, dh = r->bottom - r->top;
    for (int y = 0; y < dh; y++) {
        int dy = r->top + y;
        if (dy < 0 || dy >= dst->h) continue;
        int sy = y * sh / dh;
        const BYTE *src = bits + (size_t)(bottom_up ? sh - 1 - sy : sy) * stride;
        WORD *out = (WORD *)(dst->buf.bits + (size_t)dy * dst->pitch);
        for (int x = 0; x < dw; x++) {
            int dx = r->left + x;
            if (dx < 0 || dx >= dst->w) continue;
            const BYTE *p = src + (size_t)(x * sw / dw) * bpp;
            out[dx] = (WORD)((p[2] >> 3) << 11 | (p[1] >> 2) << 5 | p[0] >> 3);
        }
    }
}

static DWORD WINAPI video_thread(void *arg)
{
    PAVIFILE file = NULL;
    PAVISTREAM vs = NULL, as = NULL;
    PGETFRAME gf = NULL;
    Sound snd = { 0 };
    BOOL has_sound = FALSE;
    if (AVIFileOpenA(&file, v.path, OF_READ | OF_SHARE_DENY_NONE, NULL)) {
        log_line("video: cannot open %s", v.path);
        goto done;
    }
    if (AVIFileGetStream(file, &vs, streamtypeVIDEO, 0)) {
        log_line("video: no picture in %s", v.path);
        goto done;
    }
    BITMAPINFOHEADER want = { sizeof want, 0, 0, 1, 32, BI_RGB };
    AVISTREAMINFOA vi;
    AVIStreamInfoA(vs, &vi, sizeof vi);
    want.biWidth = vi.rcFrame.right - vi.rcFrame.left;
    want.biHeight = vi.rcFrame.bottom - vi.rcFrame.top;
    gf = AVIStreamGetFrameOpen(vs, &want);
    if (!gf) gf = AVIStreamGetFrameOpen(vs, NULL);
    if (!gf) {
        log_line("video: no decoder for %s (%.4s): is Ir50_32.dll there?", v.path, (char *)&vi.fccHandler);
        goto done;
    }
    if (!AVIFileGetStream(file, &as, streamtypeAUDIO, 0)) has_sound = sound_open(&snd, as);
    LONG first = AVIStreamStart(vs), frames = AVIStreamLength(vs), shown = -1;
    double fps = vi.dwScale ? (double)vi.dwRate / vi.dwScale : 15;
    log_line("video: %s, %ldx%ld, %ld frames at %.2f fps, sound %s", v.path, want.biWidth, want.biHeight, frames, fps,
             has_sound ? "yes" : "no");
    LARGE_INTEGER freq, t0, now;
    QueryPerformanceFrequency(&freq);
    QueryPerformanceCounter(&t0);
    if (has_sound) sound_fill(&snd);
    while (!v.stop) {
        LONG ms;
        if (has_sound) {
            sound_fill(&snd);
            ms = sound_ms(&snd);
        } else {
            QueryPerformanceCounter(&now);
            ms = (LONG)((now.QuadPart - t0.QuadPart) * 1000 / freq.QuadPart);
        }
        LONG frame = ms < 0 ? frames : (LONG)(ms * fps / 1000);
        if (frame >= frames && (ms < 0 || !has_sound)) break;
        if (frame >= frames) frame = frames - 1;
        if (ms >= 0) v.ms = ms;
        if (frame != shown) {
            BITMAPINFOHEADER *bi = AVIStreamGetFrame(gf, first + frame);
            if (bi) {
                draw_frame(bi, v.dst, &v.rect);
                present_frame(v.dst, &v.rect);
            }
            shown = frame;
        }
        Sleep(5);
    }
    log_line("video: %s %s at %ld ms", v.path, v.stop ? "stopped" : "ended", v.ms);
done:
    sound_close(&snd);
    if (gf) AVIStreamGetFrameClose(gf);
    if (as) AVIStreamRelease(as);
    if (vs) AVIStreamRelease(vs);
    if (file) AVIFileRelease(file);
    InterlockedExchange(&v.playing, 0);
    return 0;
}

static void video_stop(void)
{
    if (!v.thread) return;
    InterlockedExchange(&v.stop, 1);
    WaitForSingleObject(v.thread, INFINITE);
    CloseHandle(v.thread);
    v.thread = NULL;
}

/* ---- the Mfx.dll functions the game imports ---- */

static int __cdecl my_video_play(int hwnd, char *path, void *ddraw, void *surface, RECT r)
{
    char buf[MAX_PATH];
    if (!v.init) {
        AVIFileInit();
        v.init = TRUE;
    }
    video_stop();
    Surface *dst = surface_from(surface);
    const char *loc = game_localized(path, buf);
    lstrcpynA(v.path, loc ? loc : path, sizeof v.path);
    if (!dst) {
        log_line("video: %s: not our surface", v.path);
        return 0;
    }
    v.dst = dst;
    v.rect = r;
    v.ms = 0;
    v.stop = 0;
    v.playing = 1;
    v.thread = CreateThread(NULL, 0, video_thread, NULL, 0, NULL);
    log_debug("video: play %s in %s", v.path, fmt_rect(&r));
    return 1;
}

/* the game polls this in a loop while a movie plays, drawing nothing: a short sleep keeps it off the CPU */
static int __cdecl my_video_is_playing(void)
{
    if (!v.playing) return 0;
    Sleep(2);
    return 1;
}

static void __cdecl my_video_stop(void) { video_stop(); }

static int __cdecl my_video_event(int hwnd, long msg, long param) { return 1; }

static double __cdecl my_video_time(void) { return v.playing ? v.ms / 1000.0 : -1.0; }

static int __cdecl my_video_rect(void *out)
{
    if (!out || !v.playing) return 0;
    *(RECT *)out = v.rect;
    return 1;
}

static int __cdecl my_video_color_key(void) { return 0; }

/* the MCI way (only on Windows 95 in the original): played the same way, waiting for the end */
static int __cdecl my_avi_play(char *path, RECT *r)
{
    log_line("video: Mfx_AVI_Play %s", path);
    return 0;
}

void video_install(HMODULE game)
{
    static void *orig[8];
    hook_iat(game, "Mfx.dll", "?Mfx_VIDEO_Play@@YAHHPADPAX1UtagRECT@@@Z", my_video_play, &orig[0]);
    hook_iat(game, "Mfx.dll", "?Mfx_VIDEO_IsPlaying@@YAHXZ", my_video_is_playing, &orig[1]);
    hook_iat(game, "Mfx.dll", "?Mfx_VIDEO_Stop@@YAXXZ", my_video_stop, &orig[2]);
    hook_iat(game, "Mfx.dll", "?Mfx_VIDEO_GetPlaybackEvent@@YAHHJJ@Z", my_video_event, &orig[3]);
    hook_iat(game, "Mfx.dll", "?Mfx_VIDEO_GetCurrentTime@@YANXZ", my_video_time, &orig[4]);
    hook_iat(game, "Mfx.dll", "?Mfx_VIDEO_GetVideoRect@@YAHPAX@Z", my_video_rect, &orig[5]);
    hook_iat(game, "Mfx.dll", "?Mfx_VIDEO_GetColorKey@@YAHXZ", my_video_color_key, &orig[6]);
    hook_iat(game, "Mfx.dll", "?Mfx_AVI_Play@@YAHPADPAUtagRECT@@@Z", my_avi_play, &orig[7]);
}
