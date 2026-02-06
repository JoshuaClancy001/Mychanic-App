#!/usr/bin/env python3
from PIL import Image, ImageDraw
import os

def create_wrench_icon(size):
    """Create a wrench icon of the given size"""
    img = Image.new('RGB', (size, size), color='black')
    draw = ImageDraw.Draw(img)
    
    # Scale factors
    scale = size / 1024
    
    # Handle
    handle_width = max(1, int(8 * scale))
    handle_x = size // 2 - handle_width // 2
    draw.rectangle([handle_x, int(312 * scale), handle_x + handle_width, int(712 * scale)], fill='white')
    
    # Head (square)
    head_size = int(120 * scale)
    head_x = size // 2 - head_size // 2
    head_y = size // 2 - head_size // 2
    stroke_width = max(1, int(20 * scale))
    inner_stroke = max(1, int(12 * scale))
    
    draw.rectangle([head_x, head_y, head_x + head_size, head_y + head_size], outline='white', width=stroke_width)
    
    # Inner square
    inner_size = int(80 * scale)
    inner_x = size // 2 - inner_size // 2
    inner_y = size // 2 - inner_size // 2
    draw.rectangle([inner_x, inner_y, inner_x + inner_size, inner_y + inner_size], outline='white', width=inner_stroke)
    
    # Center dot
    dot_radius = max(1, int(12 * scale))
    center = size // 2
    draw.ellipse([center - dot_radius, center - dot_radius, center + dot_radius, center + dot_radius], fill='white')
    
    return img

# Create all required sizes with CORRECT dimensions
sizes = [
    (20, "Icon-App-20x20@1x.png"),      # 20x20
    (40, "Icon-App-20x20@2x.png"),      # 40x40
    (60, "Icon-App-20x20@3x.png"),      # 60x60
    (29, "Icon-App-29x29@1x.png"),      # 29x29
    (58, "Icon-App-29x29@2x.png"),      # 58x58
    (87, "Icon-App-29x29@3x.png"),      # 87x87
    (40, "Icon-App-40x40@1x.png"),      # 40x40
    (80, "Icon-App-40x40@2x.png"),      # 80x80
    (120, "Icon-App-40x40@3x.png"),     # 120x120
    (120, "Icon-App-60x60@2x.png"),     # 120x120
    (180, "Icon-App-60x60@3x.png"),     # 180x180
    (76, "Icon-App-76x76@1x.png"),      # 76x76
    (152, "Icon-App-76x76@2x.png"),     # 152x152
    (167, "Icon-App-83.5x83.5@2x.png"), # 167x167
    (1024, "Icon-App-1024x1024@1x.png"), # 1024x1024
]

for size, filename in sizes:
    img = create_wrench_icon(size)
    img.save(f"ios/Runner/Assets.xcassets/AppIcon.appiconset/{filename}")
    print(f"Created {filename} ({size}x{size})")

print("All app icons created with correct sizes!")
