import json
import sys
import chess

path = sys.argv[1] if len(sys.argv) > 1 else "Chess Hub/Resources/puzzles.json"

with open(path) as f:
    puzzles = json.load(f)

results = []
for p in puzzles:
    board = chess.Board(p["fen"])
    ep_move_indices = []
    for i, uci in enumerate(p["moves"]):
        move = chess.Move.from_uci(uci)
        if board.is_en_passant(move):
            ep_move_indices.append(i)
        board.push(move)
    if ep_move_indices:
        results.append((p["id"], ep_move_indices, p["fen"], p["moves"]))

print(f"Found {len(results)} puzzles with en passant moves (out of {len(puzzles)})")
for id_, idxs, fen, moves in results[:50]:
    print(f"id={id_} move_index={idxs} fen={fen} moves={moves}")
