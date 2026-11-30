import Foundation

/// Generated from the design's SceneWorld artboard (viewBox 0 0 460 250).
enum Art {
    static let sceneWorldBody = #"""

<path d="M30 100 Q170 -6 340 74" fill="none" stroke="currentColor" stroke-width="3" stroke-dasharray="1 9" stroke-linecap="round" opacity=".7"/>
<g stroke="#1b1b1b" stroke-linejoin="round" stroke-linecap="round">
<path d="M334 66 L366 76 L338 88 L340 77 Z" fill="#fff" stroke-width="3"/>
<g fill="#000" stroke="none" opacity=".1">
<ellipse cx="150" cy="236" rx="70" ry="6"/>
<ellipse cx="262" cy="236" rx="34" ry="6"/>
<ellipse cx="352" cy="236" rx="38" ry="6"/>
</g>
<g  transform="translate(150 234) scale(1.25 1.25)">
<ellipse cx="-24" cy="2" rx="15" ry="7" fill="#fff" stroke-width="3"/>
<ellipse cx="24" cy="2" rx="15" ry="7" fill="#fff" stroke-width="3"/>
<path d="M-52 0 C-64 -62 -42 -118 0 -118 C42 -118 64 -62 52 0 C28 7 -28 7 -52 0 Z" fill="#fff" stroke-width="3.5"/>
<path d="M0 -118 C-1 -128 -8 -136 -17 -135 C-16 -126 -9 -119 0 -118 Z" fill="#8ad07a" stroke-width="3"/>
<path d="M0 -118 C2 -128 9 -134 17 -132 C16 -124 9 -118 0 -118 Z" fill="#6fc063" stroke-width="3"/>
<ellipse cx="-31" cy="-57" rx="7" ry="4.5" fill="#ff9db0" stroke="none" opacity=".75"/>
<ellipse cx="31" cy="-57" rx="7" ry="4.5" fill="#ff9db0" stroke="none" opacity=".75"/>
<circle cx="-17" cy="-70" r="3.6" fill="#1b1b1b" stroke="none"/>
<circle cx="17" cy="-70" r="3.6" fill="#1b1b1b" stroke="none"/>
<path d="M-6 -60 Q0 -53 6 -60" fill="none" stroke-width="3"/>
<ellipse cx="-26" cy="-30" rx="13" ry="8" transform="rotate(-18 -26 -30)" fill="#fff" stroke-width="3"/>
<ellipse cx="26" cy="-30" rx="13" ry="8" transform="rotate(18 26 -30)" fill="#fff" stroke-width="3"/>
</g>
<g ><path d="M244 234 H280 M262 234 V222" fill="none" stroke-width="3.5"/>
<circle cx="262" cy="188" r="34" fill="#7cc9ff" stroke-width="3.5"/>
<path d="M246 176 q9 -11 22 -3 q5 10 -7 15 q-9 -1 -15 -12 Z" fill="#8ad07a" stroke-width="2.5"/>
<path d="M270 198 q11 -3 17 7 q-9 11 -17 -1 Z" fill="#8ad07a" stroke-width="2.5"/>
<path d="M236 188 Q262 168 288 188" fill="none" stroke-width="2" opacity=".4"/></g>
<g  transform="translate(350 234) scale(1.2 1.2)">
<path d="M24 -8 C48 -10 52 -38 40 -46" fill="none" stroke-width="13"/>
<path d="M24 -8 C48 -10 52 -38 40 -46" fill="none" stroke="#ffb454" stroke-width="7"/>
<path d="M-22 -46 L-28 -70 L-6 -54 Z" fill="#ffb454" stroke-width="3"/>
<path d="M22 -46 L28 -70 L6 -54 Z" fill="#ffb454" stroke-width="3"/>
<path d="M-27 0 C-34 -32 -22 -54 0 -54 C22 -54 34 -32 27 0 C14 5 -14 5 -27 0 Z" fill="#ffb454" stroke-width="3.2"/>
<ellipse cx="0" cy="-12" rx="14" ry="11" fill="#ffe3b8" stroke="none"/>
<circle cx="-10" cy="-34" r="2.8" fill="#1b1b1b" stroke="none"/>
<circle cx="10" cy="-34" r="2.8" fill="#1b1b1b" stroke="none"/>
<path d="M-3 -27 H3 L0 -23 Z" fill="#ff7d93" stroke="none"/>
</g>
<g ><rect x="386" y="206" width="38" height="28" rx="6" fill="#ff6b6b" stroke-width="3"/>
<path d="M396 206 v-7 h18 v7" fill="none" stroke-width="3"/>
<path d="M392 214 v14 M418 214 v14" stroke="#fff" stroke-width="3"/></g>
</g>

"""#

    static func sceneWorld(dot: String) -> SVGDocument? {
        SVGDocument.load("<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 460 250\">" + sceneWorldBody.replacingOccurrences(of: "currentColor", with: dot) + "</svg>")
    }

    /// City skyline with tower, UFO and Mochi for the add-city dialog (viewBox 0 0 360 120).
    static let skylineBody = #"""
<g stroke="#1b1b1b" stroke-linejoin="round" stroke-linecap="round"><path d="M18 9 Q18 16 25 16 Q18 16 18 23 Q18 16 11 16 Q18 16 18 9 Z" fill="#FFE066" stroke-width="1.8"></path><path d="M110 7 Q110 12 115 12 Q110 12 110 17 Q110 12 105 12 Q110 12 110 7 Z" fill="#FFE066" stroke-width="1.8"></path><path d="M150 26 Q150 30 154 30 Q150 30 150 34 Q150 30 146 30 Q150 30 150 26 Z" fill="#FFE066" stroke-width="1.8"></path><path d="M196 4 Q196 10 202 10 Q196 10 196 16 Q196 10 190 10 Q196 10 196 4 Z" fill="#FFE066" stroke-width="1.8"></path><path d="M222 30 Q222 34 226 34 Q222 34 222 38 Q222 34 218 34 Q222 34 222 30 Z" fill="#FFE066" stroke-width="1.8"></path><path d="M344 45 Q344 50 349 50 Q344 50 344 55 Q344 50 339 50 Q344 50 344 45 Z" fill="#FFE066" stroke-width="1.8"></path><path d="M60 28 Q60 32 64 32 Q60 32 60 36 Q60 32 56 32 Q60 32 60 28 Z" fill="#FFE066" stroke-width="1.8"></path><circle cx="130" cy="22" r="1.8" fill="#C9B8FF" stroke="none"></circle><circle cx="260" cy="16" r="1.8" fill="#C9B8FF" stroke="none"></circle><circle cx="36" cy="46" r="1.8" fill="#C9B8FF" stroke="none"></circle><g transform="translate(298 14) rotate(-8)"><path d="M-9 -3 Q0 -17 9 -3 Z" fill="#9BE7FF" stroke-width="2.4"></path><ellipse cx="0" cy="0" rx="22" ry="7" fill="#ff9a3c" stroke-width="2.6"></ellipse><circle cx="-12" cy="1" r="1.8" fill="#FFE066" stroke="none"></circle><circle cx="0" cy="3" r="1.8" fill="#FFE066" stroke="none"></circle><circle cx="12" cy="1" r="1.8" fill="#FFE066" stroke="none"></circle><path d="M-8 8 L-14 22 M8 8 L14 22" stroke="#FFE066" stroke-width="2" opacity=".7" fill="none"></path></g><path d="M0 108 H360" fill="none" stroke="#E1D6FF" stroke-width="3"></path><rect x="20" y="62" width="26" height="46" fill="#C9B8FF" stroke-width="2.6"></rect><path d="M25 86 h16" fill="none" stroke-width="1.6" opacity=".35"></path><rect x="50" y="42" width="22" height="66" fill="#C9B8FF" stroke-width="2.6"></rect><path d="M55 66 h12" fill="none" stroke-width="1.6" opacity=".35"></path><path d="M55 78 h12" fill="none" stroke-width="1.6" opacity=".35"></path><rect x="78" y="70" width="30" height="38" fill="#C9B8FF" stroke-width="2.6"></rect><rect x="238" y="50" width="26" height="58" fill="#C9B8FF" stroke-width="2.6"></rect><path d="M243 74 h16" fill="none" stroke-width="1.6" opacity=".35"></path><path d="M243 86 h16" fill="none" stroke-width="1.6" opacity=".35"></path><rect x="268" y="68" width="24" height="40" fill="#C9B8FF" stroke-width="2.6"></rect><rect x="296" y="38" width="30" height="70" fill="#C9B8FF" stroke-width="2.6"></rect><path d="M301 62 h20" fill="none" stroke-width="1.6" opacity=".35"></path><path d="M301 74 h20" fill="none" stroke-width="1.6" opacity=".35"></path><path d="M301 86 h20" fill="none" stroke-width="1.6" opacity=".35"></path><rect x="330" y="72" width="22" height="36" fill="#C9B8FF" stroke-width="2.6"></rect><path d="M162 108 L169 52 L177 52 L184 108 Z" fill="#fff" stroke-width="3"></path><path d="M173 52 V10" fill="none" stroke-width="3"></path><circle cx="173" cy="8" r="3" fill="#ff5a4d" stroke-width="2"></circle><ellipse cx="173" cy="60" rx="17" ry="6.5" fill="#ffd43b" stroke-width="3"></ellipse><rect x="165" y="52" width="16" height="8" rx="3" fill="#fff" stroke-width="2.6"></rect><ellipse cx="173" cy="38" rx="6" ry="3" fill="#ffd43b" stroke-width="2.4"></ellipse><path d="M120 90 l4 -10 l4 6 l6 -4 l-2 12 l6 2 l-8 4 l0 6 l-6 -4 l-6 4 l0 -6 l-8 -4 l6 -2 l-2 -12 l6 4 l4 -6 Z" fill="#ff5a4d" stroke-width="2.2" transform="translate(-30 -10) scale(.8)"></path><g transform="translate(228 108) rotate(0) scale(0.34)"><ellipse cx="-24" cy="2" rx="15" ry="7" transform="rotate(0 -24 2)" fill="#fff" stroke-width="3"></ellipse><ellipse cx="24" cy="2" rx="15" ry="7" transform="rotate(0 24 2)" fill="#fff" stroke-width="3"></ellipse><path d="M-52 0 C-64 -62 -42 -118 0 -118 C42 -118 64 -62 52 0 C28 7 -28 7 -52 0 Z" fill="#fff" stroke-width="3.5"></path><path d="M0 -118 C-1 -128 -8 -136 -17 -135 C-16 -126 -9 -119 0 -118 Z" fill="#8ad07a" stroke-width="3"></path><path d="M0 -118 C2 -128 9 -134 17 -132 C16 -124 9 -118 0 -118 Z" fill="#6fc063" stroke-width="3"></path><ellipse cx="-31" cy="-57" rx="7" ry="4.5" fill="#ff9db0" stroke="none" opacity=".75"></ellipse><ellipse cx="31" cy="-57" rx="7" ry="4.5" fill="#ff9db0" stroke="none" opacity=".75"></ellipse><path d="M-23 -67 Q-17 -76 -11 -67 M11 -67 Q17 -76 23 -67" fill="none" stroke-width="3"></path><path d="M-6 -60 Q0 -53 6 -60" fill="none" stroke-width="3"></path></g></g>
"""#

    static func skyline() -> SVGDocument? {
        SVGDocument.load("<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 360 120\">" + skylineBody + "</svg>")
    }
}
