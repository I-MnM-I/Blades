extends GutTest


func test_removes_region_and_revision_tags() -> void:
	assert_eq(TitleClean.clean("Dragon Ball Z - Budokai Tenkaichi 3 (USA) (Rev 1).rvz"), "Dragon Ball Z - Budokai Tenkaichi 3")


func test_removes_language_tags() -> void:
	assert_eq(TitleClean.clean("God of War - Ghost of Sparta (USA) (En,Fr,Es).iso"), "God of War - Ghost of Sparta")


func test_underscores_and_square_brackets() -> void:
	assert_eq(TitleClean.clean("Pokemon_Sword.xci"), "Pokemon Sword")
	assert_eq(TitleClean.clean("Hollow Knight [0100633007D48000][v0].nsp"), "Hollow Knight")


func test_keeps_dots_inside_names() -> void:
	assert_eq(TitleClean.clean("Mr. Game.nds"), "Mr. Game")


func test_normalise() -> void:
	assert_eq(TitleClean.normalise("LEGO Batman 2: DC Super Heroes"), "legobatman2dcsuperheroes")
	assert_eq(TitleClean.normalise("Pokémon Sword"), TitleClean.normalise("Pokémon  sword!"))
