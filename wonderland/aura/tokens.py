from dataclasses import dataclass


@dataclass(frozen=True)
class ColorToken:
    name: str
    hex: str
    rgb: tuple[int, int, int]
    css_var: str


@dataclass(frozen=True)
class AURAPalette:
    primary_accent: ColorToken = ColorToken(
        "primary_accent", "#B00040", (176, 0, 64), "--aura-primary"
    )
    violet: ColorToken = ColorToken("violet", "#AA00FF", (170, 0, 255), "--aura-violet")
    green: ColorToken = ColorToken("green", "#00FF66", (0, 255, 102), "--aura-green")
    blue: ColorToken = ColorToken("blue", "#00F0FF", (0, 240, 255), "--aura-blue")
    dark_base: ColorToken = ColorToken("dark_base", "#05070A", (5, 7, 10), "--aura-dark-base")
    surface_base: ColorToken = ColorToken("surface_base", "#05070A", (13, 17, 23), "--aura-surface")
    text_primary: ColorToken = ColorToken(
        "text_primary", "#F0F6FC", (240, 246, 252), "--aura-text-primary"
    )

    def _all_tokens(self) -> tuple[ColorToken, ...]:
        return (
            self.primary_accent,
            self.violet,
            self.green,
            self.blue,
            self.dark_base,
            self.surface_base,
            self.text_primary,
        )

    def by_name(self, name: str) -> ColorToken | None:
        for token in self._all_tokens():
            if token.name == name:
                return token
        return None

    def as_dict(self) -> dict[str, str]:
        return {token.css_var: token.hex for token in self._all_tokens()}

    def has_token(self, name: str) -> bool:
        return self.by_name(name) is not None
