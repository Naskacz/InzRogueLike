Sprite'y przeciwników (16x16, 4 kierunki x 4 klatki chodu)

Układ arkusza postaci (np. ArchererGoblin.png, 64x64):
  wiersz 0 = dół (przód), wiersz 1 = góra (tył),
  wiersz 2 = prawo, wiersz 3 = lewo,
  kolumny 0..3 = klatki animacji chodu.
W Godot: Sprite2D/AnimatedSprite2D -> Hframes = 4, Vframes = 4, filtr Nearest.

Efekty ataków (osobne pliki):
  fx_arrow.png         8x8   strzała łucznika
  fx_sniper_bolt.png   12x4  przebijający pocisk snajpera
  fx_shard.png         6x6   odłamek reflektora
  fx_aoe_ring.png      32x32 okrąg AoE kultysty
  fx_puddle.png        24x16 kałuża DoT pluwacza
  fx_landing_ring.png  48x48 kółko lądowania skoczka cienia
  fx_shield_arc.png    24x24 łuk tarczy
  fx_aura_hex.png      32x32 aura odbijająca reflektora
  fx_bomb_fuse.png     4x4   iskra lontu bombera
  fx_stun.png          16x16 gwiazdki ogłuszenia

Uwaga: Spitter, BruteGolem i Sniper nie mają skryptów w projekcie
(*_enemy.gd), więc ich grafiki są tylko wizualne i nie mają zachowania.
