import os
import urllib.request

# Configuration
base_url = "https://raw.githubusercontent.com/lichess-org/lila/master/public/piece/cburnett/"
pieces = [
    "wK.svg", "wQ.svg", "wR.svg", "wB.svg", "wN.svg", "wP.svg",
    "bK.svg", "bQ.svg", "bR.svg", "bB.svg", "bN.svg", "bP.svg"
]
output_folder = "chess_pieces"

# Create folder if it doesn't exist
if not os.path.exists(output_folder):
    os.makedirs(output_folder)

# Download files
for piece in pieces:
    url = base_url + piece
    file_path = os.path.join(output_folder, piece)
    print(f"Downloading {piece}...")
    urllib.request.urlretrieve(url, file_path)

print("\nDone! All pieces are in the 'chess_pieces' folder.")