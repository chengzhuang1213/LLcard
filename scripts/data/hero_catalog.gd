class_name HeroCatalog
extends RefCounted

const HEROES: Array[Dictionary] = [
	{
		"id": "eli",
		"name": "绚濑绘里",
		"role": "随从强化",
		"power_name": "学生会指导",
		"power_text": "1费：使一个友方随从永久获得+1攻击。",
		"portrait": "res://assets/heroes/eli.png",
	},
	{
		"id": "yoshiko",
		"name": "津岛善子",
		"role": "卖血法术",
		"power_name": "堕天仪式",
		"power_text": "1费：对自己和一个随从各造成1点伤害。",
		"portrait": "res://assets/heroes/yoshiko.png",
	},
	{
		"id": "kotori",
		"name": "南小鸟",
		"role": "治疗站场",
		"power_name": "温柔照料",
		"power_text": "1费：为自己或一个友方随从恢复1点生命。",
		"portrait": "res://assets/heroes/kotori.png",
	},
]

static func all_heroes() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for hero: Dictionary in HEROES:
		result.append(hero.duplicate(true))
	return result

static func get_hero(hero_id: String) -> Dictionary:
	for hero: Dictionary in HEROES:
		if hero.id == hero_id:
			return hero.duplicate(true)
	return {}

