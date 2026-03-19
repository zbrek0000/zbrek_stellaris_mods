magick $(find flags -mindepth 2 -maxdepth 2 -type f -name '*.dds' ! -path '*/small/*' ! -path '*/map/*' | sort -R | head -n 20) -resize 250x250 -gravity center -background black -alpha remove -alpha off -delay 100 -loop 0 output.gif
magick logo_base.png null: \( output.gif -coalesce \) -gravity south -geometry +0+10 -layers composite logo.gif
mv logo.gif thumbnail.png