#!/usr/bin/env python3
"""One-off script: injects localized names for the raw Lichess/chess.com puzzle
theme tags (see Puzzle.themes / puzzles.json) that have no corresponding
PuzzleTheme enum case — the dictionary in PuzzleTheme.swift's
`rawThemeTagDisplayNames`. These are shown as capsules in the "Themes" section
of PuzzleSolverView. Safe to re-run — skips any key that already exists.
"""
import json
import sys

LANGS = ["de", "en", "es", "fr", "it", "ja", "nb", "pl", "pt-BR", "sv", "uk"]

# Each entry: (english name, {lang: name})
THEMES = [
    ("Advantage",
     {"de": "Vorteil", "es": "Ventaja", "fr": "Avantage", "it": "Vantaggio",
      "ja": "優勢", "nb": "Fordel", "pl": "Przewaga", "pt-BR": "Vantagem",
      "sv": "Fördel", "uk": "Перевага"}),

    ("Crushing",
     {"de": "Vernichtend", "es": "Aplastante", "fr": "Écrasant", "it": "Schiacciante",
      "ja": "圧倒的", "nb": "Knusende", "pl": "Miażdżący", "pt-BR": "Esmagador",
      "sv": "Förkrossande", "uk": "Нищівна"}),

    ("Equality",
     {"de": "Ausgleich", "es": "Igualdad", "fr": "Égalité", "it": "Parità",
      "ja": "互角", "nb": "Utjevning", "pl": "Wyrównanie", "pt-BR": "Igualdade",
      "sv": "Utjämning", "uk": "Рівність"}),

    ("Master Game",
     {"de": "Meisterpartie", "es": "Partida de maestros", "fr": "Partie de maîtres",
      "it": "Partita tra maestri", "ja": "マスターの対局", "nb": "Mesterparti",
      "pl": "Partia mistrzów", "pt-BR": "Partida de mestres", "sv": "Mästarparti",
      "uk": "Партія майстрів"}),

    ("Master vs Master",
     {"de": "Meister gegen Meister", "es": "Maestro contra maestro",
      "fr": "Maître contre maître", "it": "Maestro contro maestro",
      "ja": "マスター対マスター", "nb": "Mester mot mester",
      "pl": "Mistrz kontra mistrz", "pt-BR": "Mestre contra mestre",
      "sv": "Mästare mot mästare", "uk": "Майстер проти майстра"}),

    ("Super GM",
     {"de": "Super-Großmeister", "es": "Supergran maestro", "fr": "Super grand maître",
      "it": "Super Gran Maestro", "ja": "スーパーグランドマスター", "nb": "Supergrandmester",
      "pl": "Super arcymistrz", "pt-BR": "Supergrande mestre", "sv": "Superstormästare",
      "uk": "Супергросмейстер"}),

    ("Short",
     {"de": "Kurz", "es": "Corta", "fr": "Courte", "it": "Breve",
      "ja": "短手数", "nb": "Kort", "pl": "Krótka", "pt-BR": "Curta",
      "sv": "Kort", "uk": "Коротка"}),

    ("Long",
     {"de": "Lang", "es": "Larga", "fr": "Longue", "it": "Lunga",
      "ja": "長手数", "nb": "Lang", "pl": "Długa", "pt-BR": "Longa",
      "sv": "Lång", "uk": "Довга"}),

    ("Very Long",
     {"de": "Sehr lang", "es": "Muy larga", "fr": "Très longue", "it": "Molto lunga",
      "ja": "超長手数", "nb": "Svært lang", "pl": "Bardzo długa", "pt-BR": "Muito longa",
      "sv": "Mycket lång", "uk": "Дуже довга"}),

    ("One Move",
     {"de": "Ein Zug", "es": "Una jugada", "fr": "Un coup", "it": "Una mossa",
      "ja": "一手", "nb": "Ett trekk", "pl": "Jeden ruch", "pt-BR": "Um lance",
      "sv": "Ett drag", "uk": "Один хід"}),

    ("Castling",
     {"de": "Rochade", "es": "Enroque", "fr": "Roque", "it": "Arrocco",
      "ja": "キャスリング", "nb": "Rokade", "pl": "Roszada", "pt-BR": "Roque",
      "sv": "Rockad", "uk": "Рокіровка"}),

    ("En Passant",
     {"de": "En passant", "es": "Al paso", "fr": "En passant", "it": "En passant",
      "ja": "アンパッサン", "nb": "En passant", "pl": "Bicie w przelocie",
      "pt-BR": "En passant", "sv": "En passant", "uk": "Взяття на проході"}),

    ("Interference",
     {"de": "Interferenz", "es": "Interferencia", "fr": "Interférence",
      "it": "Interferenza", "ja": "遮断", "nb": "Interferens", "pl": "Zasłona",
      "pt-BR": "Interferência", "sv": "Interferens", "uk": "Перекриття"}),

    ("Collinear Move",
     {"de": "Zug auf derselben Linie", "es": "Jugada en la misma línea",
      "fr": "Coup sur la même ligne", "it": "Mossa sulla stessa linea",
      "ja": "同一ライン上の手", "nb": "Trekk på samme linje",
      "pl": "Ruch na tej samej linii", "pt-BR": "Lance na mesma linha",
      "sv": "Drag på samma linje", "uk": "Хід по тій самій лінії"}),

    ("Underpromotion",
     {"de": "Unterverwandlung", "es": "Subpromoción", "fr": "Sous-promotion",
      "it": "Sottopromozione", "ja": "アンダープロモーション", "nb": "Underforvandling",
      "pl": "Podpromocja", "pt-BR": "Subpromoção", "sv": "Underbefordran",
      "uk": "Неповне перетворення"}),

    ("Checkmate",
     {"de": "Matt", "es": "Mate", "fr": "Mat", "it": "Matto",
      "ja": "チェックメイト", "nb": "Matt", "pl": "Mat", "pt-BR": "Xeque-mate",
      "sv": "Matt", "uk": "Мат"}),

    ("Hook Mate",
     {"de": "Hakenmatt", "es": "Mate de gancho", "fr": "Mat du crochet",
      "it": "Matto del gancio", "ja": "フックメイト", "nb": "Krokmatt",
      "pl": "Mat hakiem", "pt-BR": "Mate de gancho", "sv": "Krokmatt",
      "uk": "Гачковий мат"}),

    ("Anastasia's Mate",
     {"de": "Anastasia-Matt", "es": "Mate de Anastasia", "fr": "Mat d'Anastasia",
      "it": "Matto di Anastasia", "ja": "アナスタシアメイト", "nb": "Anastasia-matt",
      "pl": "Mat Anastazji", "pt-BR": "Mate de Anastasia", "sv": "Anastasiamatt",
      "uk": "Мат Анастасії"}),

    ("Arabian Mate",
     {"de": "Arabisches Matt", "es": "Mate árabe", "fr": "Mat arabe",
      "it": "Matto arabo", "ja": "アラビアンメイト", "nb": "Arabisk matt",
      "pl": "Mat arabski", "pt-BR": "Mate árabe", "sv": "Arabisk matt",
      "uk": "Арабський мат"}),

    ("Balestra Mate",
     {"de": "Balestra-Matt", "es": "Mate balestra", "fr": "Mat balestra",
      "it": "Matto balestra", "ja": "バレストラメイト", "nb": "Balestra-matt",
      "pl": "Mat balestra", "pt-BR": "Mate balestra", "sv": "Balestramatt",
      "uk": "Мат балестра"}),

    ("Blind Swine Mate",
     {"de": "Matt der blinden Schweine", "es": "Mate de los cerdos ciegos",
      "fr": "Mat des cochons aveugles", "it": "Matto dei maiali ciechi",
      "ja": "ブラインドスワインメイト", "nb": "Matt med de blinde grisene",
      "pl": "Mat ślepych świń", "pt-BR": "Mate dos porcos cegos",
      "sv": "Matt med de blinda grisarna", "uk": "Мат сліпих свиней"}),

    ("Boden's Mate",
     {"de": "Boden-Matt", "es": "Mate de Boden", "fr": "Mat de Boden",
      "it": "Matto di Boden", "ja": "ボーデンメイト", "nb": "Boden-matt",
      "pl": "Mat Bodena", "pt-BR": "Mate de Boden", "sv": "Bodenmatt",
      "uk": "Мат Бодена"}),

    ("Corner Mate",
     {"de": "Eckmatt", "es": "Mate en el rincón", "fr": "Mat du coin",
      "it": "Matto d'angolo", "ja": "コーナーメイト", "nb": "Hjørnematt",
      "pl": "Mat w rogu", "pt-BR": "Mate no canto", "sv": "Hörnmatt",
      "uk": "Мат у кутку"}),

    ("Double Bishop Mate",
     {"de": "Doppelläufermatt", "es": "Mate de doble alfil", "fr": "Mat des deux fous",
      "it": "Matto dei due alfieri", "ja": "ダブルビショップメイト", "nb": "Dobbeltløpermatt",
      "pl": "Mat dwóch gońców", "pt-BR": "Mate de dois bispos", "sv": "Dubbellöparmatt",
      "uk": "Мат двома слонами"}),

    ("Dovetail Mate",
     {"de": "Schwalbenschwanzmatt", "es": "Mate de cola de milano",
      "fr": "Mat en queue d'aronde", "it": "Matto a coda di rondine",
      "ja": "ドヴテールメイト", "nb": "Svalehalematt", "pl": "Mat jaskółczy ogon",
      "pt-BR": "Mate de cauda de andorinha", "sv": "Svalstjärtsmatt",
      "uk": "Мат ластівчин хвіст"}),

    ("Epaulette Mate",
     {"de": "Epaulettenmatt", "es": "Mate de charretera", "fr": "Mat de l'épaulette",
      "it": "Matto a spallina", "ja": "エポーレットメイト", "nb": "Epålettmatt",
      "pl": "Mat epoletowy", "pt-BR": "Mate de dragona", "sv": "Epålettmatt",
      "uk": "Погонний мат"}),

    ("Kill Box Mate",
     {"de": "Kill-Box-Matt", "es": "Mate de caja mortal", "fr": "Mat de la boîte mortelle",
      "it": "Matto della kill box", "ja": "キルボックスメイト", "nb": "Kill box-matt",
      "pl": "Mat skrzynki śmierci", "pt-BR": "Mate da caixa mortal", "sv": "Kill box-matt",
      "uk": "Мат «смертельна коробка»"}),

    ("Morphy's Mate",
     {"de": "Morphy-Matt", "es": "Mate de Morphy", "fr": "Mat de Morphy",
      "it": "Matto di Morphy", "ja": "モーフィーメイト", "nb": "Morphy-matt",
      "pl": "Mat Morphy'ego", "pt-BR": "Mate de Morphy", "sv": "Morphymatt",
      "uk": "Мат Морфі"}),

    ("Smothered Mate",
     {"de": "Erstickungsmatt", "es": "Mate sofocado", "fr": "Mat étouffé",
      "it": "Matto soffocato", "ja": "窒息詰め", "nb": "Kvelningsmatt",
      "pl": "Mat duszony", "pt-BR": "Mate abafado", "sv": "Kvävningsmatt",
      "uk": "Задушений мат"}),

    ("Swallow's Tail Mate",
     {"de": "Schwalbenschwanzmatt", "es": "Mate de cola de golondrina",
      "fr": "Mat en queue d'hirondelle", "it": "Matto a coda di rondine",
      "ja": "スワローテイルメイト", "nb": "Svalehalematt", "pl": "Mat jaskółczy ogon",
      "pt-BR": "Mate de cauda de andorinha", "sv": "Svalstjärtsmatt",
      "uk": "Мат ластівчин хвіст"}),

    ("Triangle Mate",
     {"de": "Dreiecksmatt", "es": "Mate del triángulo", "fr": "Mat du triangle",
      "it": "Matto del triangolo", "ja": "トライアングルメイト", "nb": "Trekantmatt",
      "pl": "Mat trójkątny", "pt-BR": "Mate do triângulo", "sv": "Triangelmatt",
      "uk": "Трикутний мат"}),

    ("Vukovic Mate",
     {"de": "Vuković-Matt", "es": "Mate de Vukovic", "fr": "Mat de Vukovic",
      "it": "Matto di Vukovic", "ja": "ヴコビッチメイト", "nb": "Vukovic-matt",
      "pl": "Mat Vukovicia", "pt-BR": "Mate de Vukovic", "sv": "Vukovicmatt",
      "uk": "Мат Вуковича"}),

    ("Endgame",
     {"de": "Endspiel", "es": "Final", "fr": "Finale", "it": "Finale",
      "ja": "エンドゲーム", "nb": "Sluttspill", "pl": "Końcówka", "pt-BR": "Final",
      "sv": "Slutspel", "uk": "Ендшпіль"}),

    ("Middlegame",
     {"de": "Mittelspiel", "es": "Medio juego", "fr": "Milieu de partie",
      "it": "Mediogioco", "ja": "中盤", "nb": "Midtspill", "pl": "Gra środkowa",
      "pt-BR": "Meio-jogo", "sv": "Mellanspel", "uk": "Середина гри"}),

    ("X-Ray Attack",
     {"de": "Röntgenangriff", "es": "Ataque de rayos X", "fr": "Attaque aux rayons X",
      "it": "Attacco a raggi X", "ja": "Xレイ攻撃", "nb": "Røntgenangrep",
      "pl": "Atak rentgenowski", "pt-BR": "Ataque de raio X", "sv": "Röntgenangrepp",
      "uk": "Рентгенівська атака"}),
]


def make_entry(en_text, translations):
    localizations = {}
    for lang in LANGS:
        value = en_text if lang == "en" else translations[lang]
        localizations[lang] = {"stringUnit": {"state": "translated", "value": value}}
    return {"extractionState": "manual", "localizations": localizations}


def inject(path):
    with open(path, "r", encoding="utf-8") as f:
        data = json.load(f)

    strings = data["strings"]
    added = 0
    skipped = 0
    for name_en, name_tr in THEMES:
        if name_en not in strings:
            strings[name_en] = make_entry(name_en, name_tr)
            added += 1
        else:
            skipped += 1

    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2, sort_keys=False)
        f.write("\n")

    print(f"{path}: added {added} keys, skipped {skipped} (already present)")


if __name__ == "__main__":
    for p in sys.argv[1:]:
        inject(p)
