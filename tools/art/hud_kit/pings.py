"""Comic ping stickers, SVG inner markup for a 128 × 128 viewBox."""

_outline = 'stroke="#0f1a3a" stroke-width="5" stroke-linejoin="round" stroke-linecap="round"'


def _sticker(icon, fill="#fff5da"):
    return (
        '<path d="M18 13 L107 13 119 26 119 88 106 102 65 102 43 120 42 102 19 102 8 89 8 27Z" fill="#0f1a3a" transform="translate(3 4)"/>'
        f'<path d="M18 10 L107 10 119 23 119 85 106 99 65 99 43 117 42 99 19 99 8 86 8 24Z" fill="{fill}" {_outline}/>'
        '<path d="M19 30 L19 25 25 20 39 20" fill="none" stroke="#fff5da" stroke-width="3" stroke-linecap="round"/>'
        + icon
    )


pings = {
    "look_here": _sticker(
        f'<path d="M23 55 Q64 16 105 55 Q64 94 23 55Z" fill="#fff5da" {_outline}/>'
        f'<circle cx="64" cy="55" r="17" fill="#f5b800" {_outline}/>'
        '<circle cx="64" cy="55" r="8" fill="#0f1a3a"/><circle cx="68" cy="50" r="3" fill="#fff5da"/>',
        "#f5b800"),
    "go_here": _sticker(
        f'<path d="M28 43 L69 43 69 28 101 55 69 82 69 67 28 67Z" fill="#f5b800" {_outline}/>'
        '<path d="M37 49 H59" stroke="#fff5da" stroke-width="4" stroke-linecap="round"/>'),
    "danger": _sticker(
        f'<path d="M64 23 L104 83 24 83Z" fill="#e63946" {_outline}/>'
        '<path d="M64 41 V59" stroke="#fff5da" stroke-width="7" stroke-linecap="round"/>'
        '<circle cx="64" cy="71" r="4" fill="#fff5da"/>'),
    "need_help": _sticker(
        f'<path d="M52 26 H76 V43 H93 V67 H76 V84 H52 V67 H35 V43 H52Z" fill="#e63946" {_outline}/>'
        '<path d="M59 34 H68" stroke="#fff5da" stroke-width="3" stroke-linecap="round"/>'),
    "loot": _sticker(
        f'<path d="M29 48 L40 32 H88 L99 48 V79 H29Z" fill="#f5b800" {_outline}/>'
        f'<path d="M29 49 H99 V60 H29Z" fill="#e63946" {_outline}/>'
        f'<rect x="56" y="52" width="16" height="18" rx="3" fill="#fff5da" {_outline}/>'
        '<circle cx="64" cy="61" r="3" fill="#0f1a3a"/>'),
    "nice": _sticker(
        f'<path d="M64 23 L75 43 99 46 82 63 86 85 64 74 42 85 46 63 29 46 53 43Z" fill="#f5b800" {_outline}/>'
        '<path d="M57 49 L64 36" stroke="#fff5da" stroke-width="4" stroke-linecap="round"/>'),
    "thanks": _sticker(
        f'<path d="M64 83 C55 73 28 59 29 42 C30 23 52 23 64 39 C76 23 98 23 99 42 C100 59 73 73 64 83Z" fill="#e63946" {_outline}/>'
        '<path d="M38 43 Q40 33 49 34" fill="none" stroke="#fff5da" stroke-width="4" stroke-linecap="round"/>'),
    "wait": _sticker(
        f'<path d="M43 28 H85 V36 L72 54 85 72 V82 H43 V72 L56 54 43 36Z" fill="#fff5da" {_outline}/>'
        '<path d="M51 38 H77 L64 51Z M51 75 L64 61 77 75Z" fill="#f5b800" stroke="#0f1a3a" stroke-width="3" stroke-linejoin="round"/>'
        f'<path d="M39 27 H89 M39 83 H89" fill="none" {_outline}/>'),
}
