class_name TraitsDictionary
extends RefCounted

const DATA = {
	"brave": {
		"name": "Храбрый",
		"desc": "Сложнее сломить мораль при потерях.",
		"type": "positive"
	},
	"enduring": {
		"name": "Выносливый",
		"desc": "Меньше устает во время патрулирования.",
		"type": "positive"
	},
	"fast_learner": {
		"name": "Способный",
		"desc": "Получает на 20% больше опыта.",
		"type": "positive"
	},
	"loyal": {
		"name": "Верный",
		"desc": "Почти никогда не дезертирует.",
		"type": "positive"
	},
	"coward": {
		"name": "Трус",
		"desc": "При потерях в отряде мораль сильно падает.",
		"type": "negative"
	},
	"lazy": {
		"name": "Ленивый",
		"desc": "Быстрее устает.",
		"type": "negative"
	},
	"greedy": {
		"name": "Жадный",
		"desc": "Требует больше золота, иначе теряет мораль.",
		"type": "negative"
	}
}

static func get_trait_name(id: String) -> String:
	if DATA.has(id):
		return DATA[id].get("name", id)
	return id

static func get_trait_desc(id: String) -> String:
	if DATA.has(id):
		return DATA[id].get("desc", "")
	return ""

static func get_random_trait(only_positive: bool = false, exclude: Array[String] = []) -> String:
	var keys = DATA.keys()
	keys.shuffle()
	
	for k in keys:
		if k in exclude:
			continue
		if only_positive and DATA[k]["type"] != "positive":
			continue
		return k
		
	return ""
