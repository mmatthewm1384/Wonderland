from wonderland.aura.tokens import AURAPalette


class AURATheme:
    def __init__(self, palette: AURAPalette | None = None) -> None:
        self.palette = palette or AURAPalette()

    def generate_css_variables(self) -> str:
        """Generate root CSS variables block for UI rendering surfaces."""
        lines = [":root {"]
        for css_var, hex_val in self.palette.as_dict().items():
            lines.append(f"  {css_var}: {hex_val};")
        lines.append("}")
        return "\n".join(lines)

    def export_json(self) -> dict:
        """Export raw token mapping for downstream clients and HUD interfaces."""
        return {
            "name": "AURA",
            "version": "1.0.0",
            "colors": {
                token.name: {"hex": token.hex, "rgb": token.rgb, "cssVar": token.css_var}
                for token in [
                    self.palette.primary_accent,
                    self.palette.violet,
                    self.palette.green,
                    self.palette.blue,
                    self.palette.dark_base,
                    self.palette.surface_base,
                    self.palette.text_primary,
                ]
            },
        }
