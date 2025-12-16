
import os

file_path = r"d:\keshwani_digital\lib\screens\home_screen.dart"
append_path = r"d:\keshwani_digital\packages\.print_preview_dialog.dart"

try:
    with open(file_path, "r", encoding="utf-8") as f:
        lines = f.readlines()
    
    # Keep first 2133 lines (0 to 2133)
    if len(lines) > 2133:
        lines = lines[:2133]
    
    with open(append_path, "r", encoding="utf-8") as f:
        append_content = f.read()
        
    with open(file_path, "w", encoding="utf-8") as f:
        f.writelines(lines)
        f.write("\n")
        f.write(append_content)
        
    print("File fixed successfully.")
    
except Exception as e:
    # If utf-8 fails, try to read as binary and identify the corruption point? 
    # Or maybe the file is mixed encoding. Let's try reading as loose as possible.
    print(f"Error: {e}")
