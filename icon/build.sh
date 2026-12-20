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
# Lens center and outer radius. From the outside in, the lens is a glass ring, a
# black plastic frame and the magnified center. Ring and frame are as wide as the
# white border of the icon.
CX=690 CY=687 R2=236 WIDTH=67
R1=$((R2 - WIDTH)) R0=$((R1 - WIDTH))
# The ring is flat inside and curves down over this width to its outer edge, where
# it bends the picture inward by up to BEND. The ring of Preview in macOS 27 bends
# several times as much, but that breaks the leaf into loose pieces.
EDGE=40 BEND=30
# magnification of the center
ZOOM=1.6
# The point of the spray seen at the lens center. It is left of the lens, as
# when looking slightly from the side, because straight below is mostly empty.
VX=630 VY=665
TMP=$(mktemp -d)
trap 'rm -r "$TMP"' EXIT
mkdir -p "$ASSETS"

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

# The glass is one whole pane, not a ring, because the system rounds every edge
# of a glass shape and the inner edge is meant to stay flat.
echo "$SVG<path d=\"$(circle $R2)\" fill=\"#FFF\"/></svg>" >"$ASSETS/pane.svg"
# Light and shade give the ring its volume: bright next to the frame, darker
# farther out, and a thin bright line inside a thin dark one at the edge.
cat >"$ASSETS/pane-shade.svg" <<EOF
$SVG
  <defs>
    <radialGradient id="shade" gradientUnits="userSpaceOnUse" cx="$CX" cy="$CY" r="$R2">
      $(stop $((R1 + 13)) "#0F3A2A" 0)
      $(stop $((R1 + 30)) "#0F3A2A" 0.13)
      $(stop $((R1 + 47)) "#0F3A2A" 0.22)
      $(stop $((R2 - 5)) "#0F3A2A" 0.18)
    </radialGradient>
    <linearGradient id="rim" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#FFF" stop-opacity="0.75"/>
      <stop offset="0.45" stop-color="#FFF" stop-opacity="0.35"/>
      <stop offset="1" stop-color="#FFF"/>
    </linearGradient>
  </defs>
  <path d="$RING" fill="url(#shade)" fill-rule="evenodd"/>
  <g fill="none">
    <circle cx="$CX" cy="$CY" r="$((R2 - 1))" stroke="#0F3A2A" stroke-opacity="0.4" stroke-width="2"/>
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
      $(stop $((R1 + 17)) "#FFF" 0.45)
      $(stop $((R1 + 44)) "#FFF" 0)
    </radialGradient>
  </defs>
  <path d="$RING" fill="url(#glow)" fill-rule="evenodd"/>
</svg>
EOF
rsvg-convert "$TMP/pane-glow.svg" -o "$ASSETS/pane-glow.png"

# Place the spray upright, at twice the size so that the magnified part stays
# sharp.
magick "cypress-leaf.png" -virtual-pixel none \
	-define distort:viewport=2048x2048+0+0 \
	-distort SRT '1088,909 0.8784 -85.12 1037.2,997.2' +repage \
	-depth 8 PNG32:"$TMP/leaf.png"

# Refract the part below the lens. The center is enlarged evenly, as a flat
# hand lens does. The ring leaves it as it is, except at the curved edge, which
# draws the picture outward and folds it back at the very end.
magick "$TMP/leaf.png" \
	-crop "$((4 * R2))x$((4 * R2))+$((2 * (CX - R2)))+$((2 * (CY - R2)))" \
	+repage "$TMP/leaf.png" -channel RGBA -fx "
		xx = i + 0.5 - w / 2; yy = j + 0.5 - h / 2; rr = hypot(xx, yy);
		tt = min(1, max(0, (rr / 2 - $R2 + $EDGE) / $EDGE));
		in = rr / 2 < $R0;
		ss = in ? 1 / $ZOOM : 1 - 2 * $BEND * (1 - sqrt(1 - tt * tt)) / rr;
		rr / 2 < $R2
			? v.p{2 * (in ? $VX : $CX) + xx * ss,
				2 * (in ? $VY : $CY) + yy * ss}
			: 0" +channel \
	-resize 50% -background none \
	-splice "$((CX - R2))x$((CY - R2))" -extent 1024x1024 \
	-depth 8 PNG32:"$TMP/lens.png"

# Split it, because the center goes above the glass and the ring below.
mask="circle $CX,$CY $CX,$((CY - R0))"
for part in DstIn:center-leaf DstOut:ring-leaf; do
	magick "$TMP/lens.png" \
		\( -size 1024x1024 xc:none -fill black -draw "$mask" \) \
		-compose "${part%:*}" -composite \
		-depth 8 PNG32:"$ASSETS/${part#*:}.png"
done

# Cut the spray away below the lens, which would show a second, smaller copy.
magick "$TMP/leaf.png" -resize 50% \
	\( -size 1024x1024 xc:none -fill black \
		-draw "circle $CX,$CY $CX,$((CY - R2))" \) \
	-compose DstOut -composite -depth 8 PNG32:"$ASSETS/leaf.png"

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
