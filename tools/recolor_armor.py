#!/usr/bin/env python3
"""
Recolor generic armor sprites to per-set palettes.
Generates overlay PNGs at assets/armor/overlays/{fit}/{class}_{style}_{piece}.png
The fit subdirectory is added at write time; the overlay path stored in
armor_sets.json stays fit-agnostic (the rig inserts the fit at lookup time).
"""

import argparse
import json
import os
import sys
from collections import Counter
from pathlib import Path
from typing import Dict, List, Tuple, Optional

try:
    from PIL import Image
except ImportError:
    print("Pillow required: pip install Pillow", file=sys.stderr)
    sys.exit(1)


# Class -> armor type mapping
CLASS_TO_TYPE = {
    "warrior": "plate",
    "mage": "robe",
    "ranger": "leather",
    "summoner": "wraps",
}

# Equipment slot -> source piece name
SLOT_TO_PIECE = {
    "head": "helmet",  # Will be resolved per-class: helmet_helm, helmet_hood, etc.
    "body": "chest",
    "legs": "legs",
    "feet": "boots",
}

# Helmet subtype per class (matches _update_armor_visuals)
CLASS_TO_HELMET = {
    "warrior": "helm",
    "mage": "hood",
    "ranger": "circlet",
    "summoner": "cowl",
}

# Equipment slot -> overlay piece suffix
SLOT_TO_OVERLAY_PIECE = {
    "head": "head",
    "body": "body",
    "legs": "leg",
    "feet": "foot",
}

# Chest variants to combine
CHEST_VARIANTS = ["", "_arm_front", "_arm_back"]


def luminance(r: int, g: int, b: int) -> float:
    """Relative luminance (sRGB)."""
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def hex_to_rgb(hex_color: str) -> Tuple[int, int, int]:
    """Convert #RRGGBB to (r, g, b)."""
    h = hex_color.lstrip("#")
    return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))


def rgb_to_hex(r: int, g: int, b: int) -> str:
    return f"#{r:02x}{g:02x}{b:02x}"


def quantize_colors(img: Image.Image, max_colors: int = 16) -> List[Tuple[int, int, int, int]]:
    """Get dominant colors from image (RGBA)."""
    # Convert to palette mode to quantize
    small = img.resize((64, 64), Image.Resampling.LANCZOS)
    pal = small.convert("P", palette=Image.Palette.ADAPTIVE, colors=max_colors)
    pal_rgb = pal.convert("RGBA")
    
    # Count colors - getcolors returns list of (count, color) tuples
    colors = pal_rgb.getcolors(pal_rgb.width * pal_rgb.height)
    if not colors:
        return []
    
    # Sort by frequency, filter transparent
    colors = [(c, count) for count, c in colors if c[3] > 0]
    colors.sort(key=lambda x: x[1], reverse=True)
    
    return [c for c, _ in colors[:max_colors]]


def build_color_map(source_colors: List[Tuple[int, int, int, int]], 
                    main_hex: str, accent_hex: str) -> Dict[Tuple[int, int, int, int], Tuple[int, int, int, int]]:
    """Map source color bands to target palette."""
    if not source_colors:
        return {}
    
    main_rgb = hex_to_rgb(main_hex)
    accent_rgb = hex_to_rgb(accent_hex)
    
    # Sort source colors by luminance
    sorted_colors = sorted(source_colors, key=lambda c: luminance(c[0], c[1], c[2]))
    
    # Identify special colors to preserve
    color_map = {}
    for c in sorted_colors:
        r, g, b, a = c
        lum = luminance(r, g, b)
        
        # Preserve near-black outlines (luminance < 30)
        if lum < 30:
            color_map[c] = (0, 0, 0, a)
        # Preserve near-white highlights (luminance > 220)
        elif lum > 220:
            color_map[c] = (255, 255, 255, a)
        else:
            color_map[c] = None  # Will remap
    
    # Remap midtones: darkest -> accent, lightest -> main
    midtones = [c for c, mapped in color_map.items() if mapped is None]
    if not midtones:
        return {c: m for c, m in color_map.items() if m is not None}
    
    midtones.sort(key=lambda c: luminance(c[0], c[1], c[2]))
    
    # Split: lower half -> accent, upper half -> main
    mid = len(midtones) // 2
    for i, c in enumerate(midtones):
        if i < mid:
            # Darker midtones -> accent color
            r, g, b, a = c
            ar, ag, ab = accent_rgb
            color_map[c] = (ar, ag, ab, a)
        else:
            # Lighter midtones -> main color
            r, g, b, a = c
            mr, mg, mb = main_rgb
            color_map[c] = (mr, mg, mb, a)
    
    return color_map


def apply_recolor(source_img: Image.Image, color_map: Dict) -> Image.Image:
    """Apply color mapping to image."""
    result = source_img.convert("RGBA")
    pixels = result.load()
    width, height = result.size
    
    for y in range(height):
        for x in range(width):
            pixel = pixels[x, y]
            if pixel in color_map and color_map[pixel] is not None:
                pixels[x, y] = color_map[pixel]
    
    return result


def load_and_combine_chest(type_name: str, fit: str, base_path: Path) -> Optional[Image.Image]:
    """Load chest + arm_front + arm_back and combine into single image."""
    chest_path = base_path / f"{type_name}_chest_{fit}.png"
    if not chest_path.exists():
        return None
    
    chest = Image.open(chest_path).convert("RGBA")
    width, height = chest.size
    combined = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    combined.paste(chest, (0, 0), chest)
    
    # Overlay arm variants if they exist
    for variant in ["_arm_front", "_arm_back"]:
        variant_path = base_path / f"{type_name}_chest_{fit}{variant}.png"
        if variant_path.exists():
            arm = Image.open(variant_path).convert("RGBA")
            combined.paste(arm, (0, 0), arm)
    
    return combined


def load_source_sprite(type_name: str, piece: str, fit: str, base_path: Path, helmet_subtype: str = "helm") -> Optional[Image.Image]:
    """Load source sprite for a piece."""
    if piece == "chest":
        return load_and_combine_chest(type_name, fit, base_path)
    
    # Helmet: use generic helmet_{subtype} (no gender/body variants, no type prefix)
    if piece == "helmet":
        helmet_path = base_path / f"helmet_{helmet_subtype}.png"
        if helmet_path.exists():
            return Image.open(helmet_path).convert("RGBA")
        return None
    
    # Boots, legs
    sprite_path = base_path / f"{type_name}_{piece}_{fit}.png"
    if sprite_path.exists():
        return Image.open(sprite_path).convert("RGBA")
    return None


def get_set_colors(set_data: Dict) -> Tuple[str, str]:
    """Extract main and accent color from a set (all pieces share colors)."""
    pieces = set_data.get("pieces", [])
    if not pieces:
        return "#888888", "#aaaaaa"
    
    # We don't have ItemRegistry here, but all pieces in a set share icon_color/icon_accent
    # The JSON stores these on each piece. Since we can't load ItemDef, we'll read from
    # the first piece's data if available, or use defaults.
    # Actually, the set data might not have colors directly. We need to infer from
    # the item registry. For now, we'll need to load from the items data.
    return "#888888", "#aaaaaa"  # Placeholder - will be filled by caller


def load_items_data() -> Dict:
    """Load armor_catalog.json to get colors for each item."""
    items_path = Path("data/armor_catalog.json")
    if not items_path.exists():
        return {}
    with open(items_path) as f:
        data = json.load(f)
    return {item["id"]: item for item in data.get("items", [])}


def main():
    parser = argparse.ArgumentParser(description="Recolor armor sprites to per-set palettes")
    parser.add_argument("--fit", default="male_average", help="Gender_body fit variant")
    parser.add_argument("--force", action="store_true", help="Overwrite existing files")
    parser.add_argument("--dry-run", action="store_true", help="Print plan only")
    parser.add_argument("--self-test", action="store_true", help="Run self-test and exit")
    args = parser.parse_args()
    
    # Load data
    with open("data/armor_sets.json") as f:
        armor_data = json.load(f)
    
    items_data = load_items_data()
    sets = armor_data.get("sets", [])
    
    if args.self_test:
        # Quick self-test: recolor one warrior set
        test_set = next(s for s in sets if s["class"] == "warrior")
        print(f"Self-test: {test_set['id']} (style {test_set['style']})")
        
        # Get colors from first piece
        first_piece_id = str(test_set["pieces"][0])
        if first_piece_id in items_data:
            item = items_data[first_piece_id]
            main_hex = item.get("icon_color", "#888888")
            accent_hex = item.get("icon_accent", "#aaaaaa")
        else:
            main_hex, accent_hex = "#888888", "#aaaaaa"
        
        base_path = Path("assets/sprites/character/armor")
        type_name = CLASS_TO_TYPE[test_set["class"]]
        helmet_subtype = CLASS_TO_HELMET[test_set["class"]]
        
        # Test body piece
        src = load_source_sprite(type_name, "chest", args.fit, base_path, helmet_subtype)
        if src is None:
            print("FAIL: Could not load source sprite")
            sys.exit(1)
        
        colors = quantize_colors(src)
        color_map = build_color_map(colors, main_hex, accent_hex)
        result = apply_recolor(src, color_map)
        
        # Verify
        assert result.size == src.size, "Output size mismatch"
        non_transparent = sum(1 for y in range(result.height) for x in range(result.width) if result.getpixel((x, y))[3] > 0)
        assert non_transparent > 0, "No non-transparent pixels"
        
        print(f"  Source: {src.size}, colors: {len(colors)}")
        print(f"  Output: {result.size}, non-transparent pixels: {non_transparent}")
        print("  PASS")
        return
    
    # Build color lookup from armor_catalog.json
    item_colors = {}
    for item_id, item in items_data.items():
        if item.get("category") == "armor":
            item_colors[item_id] = (item.get("icon_color", "#888888"), item.get("icon_accent", "#aaaaaa"))
    
    base_path = Path("assets/sprites/character/armor")
    output_dir = Path("assets/armor/overlays")
    output_dir.mkdir(parents=True, exist_ok=True)
    output_dir = output_dir / args.fit
    output_dir.mkdir(parents=True, exist_ok=True)
    
    results = []
    generated_paths = set()  # Track unique output paths to avoid duplicate work
    
    for set_data in sets:
        set_id = set_data["id"]
        set_class = set_data["class"]
        type_name = CLASS_TO_TYPE[set_class]
        helmet_subtype = CLASS_TO_HELMET[set_class]
        
        # Get set colors from first piece
        first_piece_id = str(set_data["pieces"][0])
        main_hex, accent_hex = item_colors.get(first_piece_id, ("#888888", "#aaaaaa"))
        
        # Use the actual overlay paths from the set data
        overlay_paths = set_data.get("overlay", {})
        
        for slot in ["head", "body", "legs", "feet"]:
            overlay_path_str = overlay_paths.get(slot, "")
            if not overlay_path_str:
                results.append((set_id, slot, "NO OVERLAY PATH", "", ""))
                continue
            
            # Extract filename from res:// path
            output_name = Path(overlay_path_str).name
            output_path = output_dir / output_name
            
            # Track unique paths to avoid duplicate generation
            path_key = str(output_path)
            if path_key in generated_paths and not args.force:
                results.append((set_id, slot, "SKIP (duplicate path)", str(output_path), ""))
                continue
            if output_path.exists() and not args.force:
                results.append((set_id, slot, "SKIP (exists)", str(output_path), ""))
                continue
            
            source_piece = SLOT_TO_PIECE[slot]
            
            # Load source
            src = load_source_sprite(type_name, source_piece, args.fit, base_path, helmet_subtype)
            if src is None:
                results.append((set_id, slot, f"MISSING SOURCE: {type_name}_{source_piece}_{args.fit}", str(output_path), ""))
                continue
            
            # Recolor
            colors = quantize_colors(src)
            color_map = build_color_map(colors, main_hex, accent_hex)
            result = apply_recolor(src, color_map)
            
            if args.dry_run:
                mapped = f"main={main_hex} accent={accent_hex} bands={len([m for m in color_map.values() if m])}"
                results.append((set_id, slot, f"{type_name}_{source_piece}_{args.fit}", str(output_path), mapped))
            else:
                result.save(output_path)
                mapped = f"main={main_hex} accent={accent_hex} bands={len([m for m in color_map.values() if m])}"
                results.append((set_id, slot, f"{type_name}_{source_piece}_{args.fit}", str(output_path), mapped))
                generated_paths.add(path_key)
    
    # Print table
    print(f"{'set_id':<30} {'slot':<6} {'source':<40} {'output':<45} {'colors'}")
    print("-" * 160)
    for set_id, slot, source, output, colors in results:
        print(f"{set_id:<30} {slot:<6} {source:<40} {output:<45} {colors}")
    
    if args.dry_run:
        print(f"\nDry run complete. {len([r for r in results if not r[2].startswith('SKIP')])} files would be generated.")


if __name__ == "__main__":
    main()