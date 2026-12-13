# Sefaria → Otzaria library converter

Builds the Otzaria Lite core library (Tanach, Onkelos, Rashi, Mishnah, Bartenura,
Bavli with Rashi/Tosafot, Mishneh Torah, Shulchan Aruch, Mishnah Berurah, Tur)
from the public Sefaria-Export data.

1. `curl -LO https://raw.githubusercontent.com/Sefaria/Sefaria-Export/master/books.json`
2. `python3 sefsel.py` writes `urls.txt` (Hebrew "merged" JSON for the chosen books).
3. Download each URL into `json/<first 16 hex of md5(url + "\n")>.json`:
   `while read u; do curl -sSfo "json/$(echo "$u" | md5sum | cut -c1-16).json" "$u"; done < urls.txt`
4. `python3 convert.py json out` writes `out/אוצריא/...txt` and `out/metadata.json`.

Copy the contents of `out` next to the Otzaria Lite executable.
