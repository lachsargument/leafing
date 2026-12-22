#!/bin/sh
# Build the app icon from "cypress-leaf.png" into Leafing.icon, and compile it to
# resources/Assets.car and resources/Leafing.icns.
#
# Every layer is drawn for the full 1024 canvas that Icon Composer expects.
# legacy.svg scales the result down to the 824 body of macOS 15 and earlier.
# Needs ImageMagick 7, librsvg, Icon Composer and Xcode 26 or later.
set -eu
cd "$(dirname "$0")"

ASSETS=Leafing.icon/Assets
# The layout follows Preview of macOS 27. BORDER is the white border. From the
# outside in, the lens is a glass ring, a black plastic frame and the magnified
# center. The frame touches the right and lower edge of the panel, so that the
# glass lies half on the panel and half on the border.
BORDER=142
R2=268 WIDTH=84
R1=$((R2 - WIDTH)) R0=$((R1 - 84))
CX=$((1024 - BORDER - R1)) CY=$CX
# The part of the leaf on the panel: the point of cypress-leaf.png in the middle of
# the icon, the size and the angle.
LEAF_X=1731.5 LEAF_Y=1364.6 LEAF_SIZE=1.3119 LEAF_ANGLE=-85.12
# Tips of other branches that reach into the panel are left out if they cover
# fewer pixels than this, at twice the size.
MIN_PIECE=6000
# magnification of the center, and the point of the icon seen there
ZOOM=1.6 VX=631 VY=748
# Corner radius of the panel. It follows the corners of the icon in macOS 26, with
# radius 266. The less round icon of macOS 15 uses the same panel, because the
# matching radius of 89 looks too square inside such a wide border.
CORNER=$((266 - BORDER))
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
mkdir -p "$ASSETS"

# panel_path RADIUS: print a path for the panel, with the smooth corners that
# macOS draws. They are given as distances from the two edges, for a radius of 1.
panel_path() {
	awk -v border="$BORDER" -v radius="$1" 'BEGIN {
		n = split("1.528665 0 1.08849 0 .8684 0 .63149 .07491" \
			" .37282 .16906 .16906 .37282 .07491 .63149" \
			" 0 .8684 0 1.08849 0 1.528665", corner, " ") / 2
		for (side = 0; side < 4; side++)
			for (i = 1; i <= n; i++) {
				x = border + radius * corner[2 * i - 1]
				y = border + radius * corner[2 * i]
				for (turn = 0; turn < side; turn++) {
					old = x; x = y; y = 1024 - old
				}
				cmd = i == 1 ? (side ? "L" : "M") : i % 3 == 2 ? "C" : " "
				printf "%s%.1f %.1f", cmd, x, y
			}
		print "Z"
	}'
}

# circle RADIUS: print a path for a circle around the lens center
circle() {
	echo "M$((CX - $1)) ${CY}a$1 $1 0 1 0 $((2 * $1)) 0a$1 $1 0 1 0 -$((2 * $1)) 0Z"
}

# stop RADIUS COLOR OPACITY: print a gradient stop at a distance from the center
stop() {
	echo "<stop offset=\"$(echo "scale=4; $1 / $R2" | bc)\"" \
		"stop-color=\"$2\" stop-opacity=\"$3\"/>"
}

SVG='<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">'
RING="$(circle $R2)$(circle $R1)"

# The center hides the glass below it, so that its background is exactly the
# panel color. icon.json gives both the same color in dark mode.
echo "$SVG<path d=\"$(circle $((R0 + 1)))\" fill=\"#C8E6D5\"/></svg>" \
	>"$ASSETS/center.svg"

# The frame is matt plastic lit from above: flat, with rounded edges. The outer
# edge faces the light at the top and the inner edge faces it at the bottom. It
# goes in as a bitmap so that its blurs do not depend on the SVG support of the
# system that shows the icon.
at() {
	echo "scale=2; $1 + $2 * $WIDTH" | bc
}
cat >"$TMP/frame.svg" <<EOF
$SVG
  <defs>
    <linearGradient id="body" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#414142"/>
      <stop offset="1" stop-color="#1D1D1E"/>
    </linearGradient>
    <linearGradient id="outer" gradientUnits="userSpaceOnUse" x1="0" y1="$((CY - R1))" x2="0" y2="$((CY + R1))">
      <stop offset="0" stop-color="#FFF" stop-opacity="0.85"/>
      <stop offset="0.45" stop-color="#FFF" stop-opacity="0.3"/>
      <stop offset="0.8" stop-color="#FFF" stop-opacity="0.04"/>
    </linearGradient>
    <linearGradient id="inner" gradientUnits="userSpaceOnUse" x1="0" y1="$((CY - R1))" x2="0" y2="$((CY + R1))">
      <stop offset="0.3" stop-color="#FFF" stop-opacity="0"/>
      <stop offset="0.5" stop-color="#FFF" stop-opacity="0.2"/>
      <stop offset="0.85" stop-color="#FFF" stop-opacity="0.75"/>
    </linearGradient>
    <filter id="soft" x="-20%" y="-20%" width="140%" height="140%">
      <feGaussianBlur stdDeviation="$(at 0 0.035)"/>
    </filter>
    <filter id="shadow" x="-20%" y="-20%" width="140%" height="140%">
      <feGaussianBlur stdDeviation="6"/>
    </filter>
    <clipPath id="clip"><path d="$(circle $R1)$(circle $R0)" clip-rule="evenodd"/></clipPath>
  </defs>
  <path d="$(circle $R1)$(circle $R0)" fill-rule="evenodd" transform="translate(0 5)" opacity="0.35" filter="url(#shadow)"/>
  <g clip-path="url(#clip)" fill="none">
    <path d="$(circle $R1)" fill="url(#body)"/>
    <circle cx="$CX" cy="$CY" r="$R1" stroke="#000" stroke-width="$(at 0 0.2)" filter="url(#soft)"/>
    <circle cx="$CX" cy="$CY" r="$R0" stroke="#000" stroke-width="$(at 0 0.3)" filter="url(#soft)"/>
    <circle cx="$CX" cy="$CY" r="$(at $R1 -0.17)" stroke="url(#outer)" stroke-width="$(at 0 0.08)" filter="url(#soft)"/>
    <circle cx="$CX" cy="$CY" r="$(at $R0 0.23)" stroke="url(#inner)" stroke-width="$(at 0 0.09)" filter="url(#soft)"/>
  </g>
</svg>
EOF
rsvg-convert "$TMP/frame.svg" -o "$ASSETS/frame.png"

# The center is glass too: a thin bright line along the frame, brightest at the
# upper left, with a faint shade inside it. It is drawn because the highlight of
# the system is too wide and too jagged on such a small circle.
cat >"$TMP/center-rim.svg" <<EOF
$SVG
  <defs>
    <radialGradient id="shade" gradientUnits="userSpaceOnUse" cx="$CX" cy="$CY" r="$R2">
      $(stop $((R0 - 34)) "#2F7D5A" 0)
      $(stop $((R0 - 20)) "#2F7D5A" 0.14)
      $(stop $((R0 - 10)) "#2F7D5A" 0.26)
      $(stop $R0 "#2F7D5A" 0.21)
    </radialGradient>
    <radialGradient id="light" gradientUnits="userSpaceOnUse" cx="$CX" cy="$CY" r="$R2">
      $(stop $((R0 - 12)) "#FFF" 0)
      $(stop $((R0 - 7)) "#FFF" 0.19)
      $(stop $((R0 - 4)) "#FFF" 0.48)
      $(stop $((R0 - 1)) "#FFF" 0.95)
    </radialGradient>
    <linearGradient id="shade-fade" x1="0.3" y1="0" x2="0.5" y2="1">
      <stop offset="0" stop-color="#FFF"/>
      <stop offset="0.9" stop-color="#FFF" stop-opacity="0.25"/>
    </linearGradient>
    <linearGradient id="light-fade" x1="0.25" y1="0" x2="0.75" y2="1">
      <stop offset="0" stop-color="#FFF"/>
      <stop offset="0.5" stop-color="#FFF" stop-opacity="0.45"/>
      <stop offset="1" stop-color="#FFF" stop-opacity="0.8"/>
    </linearGradient>
    <mask id="shade-mask"><path d="$(circle $R0)" fill="url(#shade-fade)"/></mask>
    <mask id="light-mask"><path d="$(circle $R0)" fill="url(#light-fade)"/></mask>
  </defs>
  <path d="$(circle $R0)" fill="url(#shade)" mask="url(#shade-mask)"/>
  <path d="$(circle $R0)" fill="url(#light)" mask="url(#light-mask)"/>
</svg>
EOF
rsvg-convert "$TMP/center-rim.svg" -o "$ASSETS/center-rim.png"

# The glass is one whole pane, not a ring, because the system rounds every edge
# of a glass shape and the inner edge is meant to stay flat.
echo "$SVG<path d=\"$(circle $R2)\" fill=\"#FFF\"/></svg>" >"$ASSETS/pane.svg"
# Light and shade give the ring its volume: bright next to the frame, darker
# farther out, and a thin bright line inside a thin dark one at the edge.
cat >"$ASSETS/pane-shade.svg" <<EOF
$SVG
  <defs>
    <radialGradient id="shade" gradientUnits="userSpaceOnUse" cx="$CX" cy="$CY" r="$R2">
      $(stop $((R1 + 16)) "#10201A" 0)
      $(stop $((R1 + 37)) "#10201A" 0.13)
      $(stop $((R1 + 58)) "#10201A" 0.22)
      $(stop $((R2 - 5)) "#10201A" 0.18)
    </radialGradient>
    <linearGradient id="rim" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#FFF" stop-opacity="0.5"/>
      <stop offset="0.45" stop-color="#FFF" stop-opacity="0.12"/>
      <stop offset="1" stop-color="#FFF"/>
    </linearGradient>
  </defs>
  <path d="$RING" fill="url(#shade)" fill-rule="evenodd"/>
  <g fill="none">
    <circle cx="$CX" cy="$CY" r="$((R2 - 1))" stroke="#0F3A2A" stroke-opacity="0.28" stroke-width="2"/>
    <circle cx="$CX" cy="$CY" r="$((R2 - 4))" stroke="url(#rim)" stroke-width="3.5"/>
  </g>
</svg>
EOF
# The light goes below the leaf, which would look faded under it. It is a bitmap
# because Icon Composer makes an SVG that is all white opaque in dark mode.
cat >"$TMP/pane-glow.svg" <<EOF
$SVG
  <defs>
    <radialGradient id="glow" gradientUnits="userSpaceOnUse" cx="$((CX - 5))" cy="$((CY + 8))" r="$R2">
      $(stop $R1 "#FFF" 0.7)
      $(stop $((R1 + 21)) "#FFF" 0.45)
      $(stop $((R1 + 55)) "#FFF" 0)
    </radialGradient>
  </defs>
  <path d="$RING" fill="url(#glow)" fill-rule="evenodd"/>
</svg>
EOF
rsvg-convert "$TMP/pane-glow.svg" -o "$ASSETS/pane-glow.png"

# The shadow is drawn because the system shadow of a nearly clear ring is too
# faint to separate the lens from the leaf at small sizes.
CY=$((CY + 14)) && SHADOW=$(circle $((R2 + 28))) && CY=$((CY - 14))
cat >"$ASSETS/lens-shadow.svg" <<EOF
$SVG
  <defs>
    <radialGradient id="shadow" gradientUnits="userSpaceOnUse" cx="$CX" cy="$((CY + 14))" r="$((R2 + 28))">
      <stop offset="0.82" stop-color="#153528" stop-opacity="0.36"/>
      <stop offset="0.89" stop-color="#153528" stop-opacity="0.2"/>
      <stop offset="0.95" stop-color="#153528" stop-opacity="0.07"/>
      <stop offset="1" stop-color="#153528" stop-opacity="0"/>
    </radialGradient>
  </defs>
  <path d="$SHADOW$(circle $((R2 - 2)))" fill="url(#shadow)" fill-rule="evenodd"/>
</svg>
EOF

# draw_panel RADIUS OUT: draw the panel at twice the size
draw_panel() {
	echo "$SVG<path d=\"$(panel_path "$1")\" fill=\"#C8E6D5\"/></svg>" |
		rsvg-convert -w 2048 -h 2048 -o "$2"
}

# disk MODE RADIUS IN OUT: keep (DstIn) or remove (DstOut) a disk at the lens
disk() {
	magick "$3" \( -size 1024x1024 xc:none -fill black \
		-draw "circle $CX,$CY $CX,$((CY - $2))" \) \
		-compose "$1" -composite -strip -depth 8 PNG32:"$4"
}

# Draw the panel and the leaf on it, at twice the size so that the bent parts in
# the glass stay sharp.
draw_panel $CORNER "$TMP/panel.png"
magick "cypress-leaf.png" -virtual-pixel none \
	-define distort:viewport=2048x2048+0+0 -distort SRT \
	"$LEAF_X,$LEAF_Y $(echo "2 * $LEAF_SIZE" | bc) $LEAF_ANGLE 1024,1024" \
	+repage "$TMP/panel.png" -compose DstIn -composite \
	-depth 8 PNG32:"$TMP/all-leaves.png"
# Leave the small pieces out. The mask is a little wider than the leaf to keep its
# soft edge.
magick "$TMP/all-leaves.png" \( +clone -alpha extract -threshold 10% \
	-define connected-components:area-threshold=$MIN_PIECE \
	-define connected-components:mean-color=true -connected-components 8 \
	-threshold 50% -morphology Dilate Disk:3 \) \
	\( -clone 0 -alpha extract -clone 1 -compose Multiply -composite \) \
	-delete 1 -alpha off -compose CopyOpacity -composite \
	-depth 8 PNG32:"$TMP/leaf.png"
# Both stop at the lens, which would show them twice.
for layer in panel leaf; do
	magick "$TMP/$layer.png" -resize 50% "$TMP/half.png"
	disk DstOut $R2 "$TMP/half.png" "$ASSETS/$layer.png"
done

# The center enlarges the leaf evenly, as a flat hand lens does. That is about
# twice the size of the photo, so the leaf is drawn straight from it, in one step,
# and sharpened. Loose pieces are not left out here; look for them after moving
# the leaf.
magick "cypress-leaf.png" -virtual-pixel none -filter Lanczos \
	-define distort:viewport=1024x1024+0+0 -distort SRT \
	"$LEAF_X,$LEAF_Y $(echo "$LEAF_SIZE * $ZOOM" | bc) $LEAF_ANGLE \
$(echo "$CX + (512 - $VX) * $ZOOM" | bc),$(echo "$CY + (512 - $VY) * $ZOOM" | bc)" \
	+repage -channel RGB -unsharp 0x2+0.5+0.02 +channel \
	PNG32:"$TMP/center-leaf.png"
disk DstIn $R0 "$TMP/center-leaf.png" "$ASSETS/center-leaf.png"

# refract EDGE BEND IN OUT: look at a picture through the glass ring. The ring is
# flat inside and curves down over EDGE to its outer edge, where it shows the
# picture from up to BEND farther in.
refract() {
	magick "$3" \
		-crop "$((4 * R2))x$((4 * R2))+$((2 * (CX - R2)))+$((2 * (CY - R2)))" \
		+repage "$3" -channel RGBA -fx "
			xx = i + 0.5 - w / 2; yy = j + 0.5 - h / 2; rr = hypot(xx, yy);
			tt = min(1, max(0, (rr / 2 - $R2 + $1) / $1));
			ss = 1 - 2 * $2 * (1 - sqrt(1 - tt * tt)) / rr;
			rr / 2 < $R2 ? v.p{2 * $CX + xx * ss, 2 * $CY + yy * ss} : 0" \
		+channel -resize 50% -background none \
		-splice "$((CX - R2))x$((CY - R2))" -extent 1024x1024 \
		-depth 8 PNG32:"$4"
}

# The leaf bends much less than the panel. Bent as much, it would break into
# loose pieces.
refract 50 37 "$TMP/leaf.png" "$TMP/lens-leaf.png"
disk DstOut $R0 "$TMP/lens-leaf.png" "$ASSETS/ring-leaf.png"

# The strong bend draws the panel out into a long arc along the edge of the glass.
# A rounder corner keeps the panel from showing below the frame, where it would
# cut the white part in two. The color is set again because the bend mixes it
# with the black of transparent pixels.
draw_panel 200 "$TMP/round-panel.png"
refract 58 195 "$TMP/round-panel.png" "$TMP/lens-panel.png"
magick "$TMP/lens-panel.png" -fill '#C8E6D5' -colorize 100 \
	PNG32:"$TMP/lens-panel.png"
disk DstOut $R0 "$TMP/lens-panel.png" "$ASSETS/ring-panel.png"

# The panel color is too pale for a thin arc, so it gets deeper toward the edge.
rsvg-convert -o "$TMP/tint.png" <<EOF
$SVG
  <defs>
    <radialGradient id="tint" gradientUnits="userSpaceOnUse" cx="$CX" cy="$CY" r="$R2">
      $(stop $((R2 - 40)) "#5FB488" 0)
      $(stop $R2 "#5FB488" 0.85)
    </radialGradient>
  </defs>
  <path d="$(circle $R2)" fill="url(#tint)"/>
</svg>
EOF
magick "$TMP/tint.png" "$TMP/lens-panel.png" -compose DstIn -composite \
	-strip -depth 8 PNG32:"$ASSETS/ring-tint.png"

# Let Icon Composer draw the glass for macOS 15 and earlier as well. It
# writes Display P3, and it draws the highlights without antialiasing,
# which the smaller copy hides.
"/Applications/Icon Composer.app/Contents/Executables/ictool" Leafing.icon \
	--export-image --output-file "$TMP/art.png" --platform macOS \
	--rendition Default --width 1024 --height 1024 --scale 2 >/dev/null
sips -m "/System/Library/ColorSync/Profiles/sRGB Profile.icc" \
	"$TMP/art.png" --out "$TMP/art.png" >/dev/null
magick "$TMP/art.png" -resize 50% -depth 8 "$TMP/legacy-art.png"

# The README shows the icon of macOS 26. Icon Composer exports it without the
# shadow that the system adds, and then the white border is invisible on a white
# page. This shadow is measured from the icons that Apple's tools draw. It is
# softer than the one for macOS 15 in legacy.svg and also shows at the top.
magick "$TMP/art.png" -resize 206x206 \
	-background none -gravity center -extent 256x256 \
	\( +clone -channel RGB -evaluate set 0 -channel A -evaluate multiply 0.25 \
		-blur 0x3.8 +channel -roll +0+2 \) \
	+swap -composite -strip -depth 8 PNG32:readme.png

# pack the icon for macOS 15 and earlier
SET=$TMP/Leafing.iconset
mkdir "$SET"
cp legacy.svg "$TMP/"
rsvg-convert "$TMP/legacy.svg" -o "$SET/icon_512x512@2x.png"
for s in 16 32 128 256 512; do
	magick "$SET/icon_512x512@2x.png" -resize "${s}x${s}" \
		"$SET/icon_${s}x${s}.png"
done
for s in 16 32 128 256; do
	magick "$SET/icon_512x512@2x.png" -resize "$((2 * s))x$((2 * s))" \
		"$SET/icon_${s}x${s}@2x.png"
done
iconutil -c icns -o ../resources/Leafing.icns "$SET"

# Compile the icon here and commit the result, because actool comes with Xcode
# and the app has to build with only the Command Line Tools.
mkdir "$TMP/compiled"
xcrun actool Leafing.icon --compile "$TMP/compiled" --app-icon Leafing \
	--platform macosx --target-device mac --minimum-deployment-target 12.0 \
	--output-partial-info-plist "$TMP/icon.plist" >/dev/null 2>"$TMP/actool.log" ||
	{ cat "$TMP/actool.log" >&2; exit 1; }
clang -fobjc-arc -Wall -framework Foundation \
	-o "$TMP/strip-bitmaps" strip-bitmaps.m
"$TMP/strip-bitmaps" "$TMP/compiled/Assets.car"
cp "$TMP/compiled/Assets.car" ../resources/
