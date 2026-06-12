import os
import subprocess
import sys

try:
    from PIL import Image
except ImportError:
    print("Pillow not found, installing...")
    subprocess.check_call([sys.executable, "-m", "pip", "install", "Pillow"])
    from PIL import Image

def generate_icons():
    icon_path = os.path.join("asset", "icon.png")
    if not os.path.exists(icon_path):
        print(f"Error: Icon not found at {icon_path}")
        return

    res_dir = os.path.join("android", "app", "src", "main", "res")
    
    # 1. Write values/colors.xml
    values_dir = os.path.join(res_dir, "values")
    os.makedirs(values_dir, exist_ok=True)
    colors_path = os.path.join(values_dir, "colors.xml")
    with open(colors_path, "w", encoding="utf-8") as f:
        f.write('<?xml version="1.0" encoding="utf-8"?>\n')
        f.write('<resources>\n')
        f.write('    <color name="ic_launcher_background">#07070B</color>\n')
        f.write('</resources>\n')
    print(f"Created/updated colors.xml at {colors_path}")

    # 2. Write mipmap-anydpi-v26/ic_launcher.xml & ic_launcher_round.xml
    anydpi_dir = os.path.join(res_dir, "mipmap-anydpi-v26")
    os.makedirs(anydpi_dir, exist_ok=True)
    
    xml_content = (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '</adaptive-icon>\n'
    )
    
    for filename in ["ic_launcher.xml", "ic_launcher_round.xml"]:
        file_path = os.path.join(anydpi_dir, filename)
        with open(file_path, "w", encoding="utf-8") as f:
            f.write(xml_content)
        print(f"Created adaptive icon configuration at {file_path}")

    # 3. Generate launcher png files
    img = Image.open(icon_path)

    # Legacy launcher targets
    legacy_targets = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }

    for folder, size in legacy_targets.items():
        target_dir = os.path.join(res_dir, folder)
        os.makedirs(target_dir, exist_ok=True)
        
        # Save legacy launcher icon
        target_path = os.path.join(target_dir, "ic_launcher.png")
        resized_img = img.resize((size, size), Image.Resampling.LANCZOS)
        resized_img.save(target_path)
        print(f"Saved legacy {size}x{size} icon to {target_path}")

    # Adaptive foreground targets (108dp canvas size)
    adaptive_targets = {
        "mipmap-mdpi": 108,
        "mipmap-hdpi": 162,
        "mipmap-xhdpi": 216,
        "mipmap-xxhdpi": 324,
        "mipmap-xxxhdpi": 432,
    }

    for folder, canvas_size in adaptive_targets.items():
        target_dir = os.path.join(res_dir, folder)
        os.makedirs(target_dir, exist_ok=True)
        
        # Create a transparent background canvas for the foreground layer
        fg_canvas = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
        
        # Scale to 95% of the canvas size to make the icon size neat and prominent
        content_size = int(canvas_size * 0.95)
        resized_content = img.resize((content_size, content_size), Image.Resampling.LANCZOS)
        
        # Center the icon inside the transparent canvas
        offset = (canvas_size - content_size) // 2
        fg_canvas.paste(resized_content, (offset, offset))
        
        target_path = os.path.join(target_dir, "ic_launcher_foreground.png")
        fg_canvas.save(target_path)
        print(f"Saved adaptive foreground {canvas_size}x{canvas_size} icon to {target_path}")

if __name__ == "__main__":
    generate_icons()
