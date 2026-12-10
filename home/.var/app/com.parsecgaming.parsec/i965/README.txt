Copied by Claude on 2026-12-07 from host packages libva-intel-driver + libdrm.
The X230 (Ivy Bridge HD 4000) needs the i965 VA-API driver; the Flatpak runtime only ships iHD.
Parsec is pointed here with: flatpak override --user com.parsecgaming.parsec (LIBVA_* and LD_LIBRARY_PATH).
Undo: flatpak override --user --reset com.parsecgaming.parsec && rm -r this folder
Also copied host libva 2.24 (libva, -drm, -x11, -wayland): the driver needs __vaDriverInit_1_23, runtime libva is 2.22.
