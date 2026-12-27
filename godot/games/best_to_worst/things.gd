extends RefCounted
## Small things people like more or less, by kind so that five of them come from
## different ones. All written for this game.

const KINDS := {
	"Weather and outside": [
		"Rain on the window", "First snow", "Warm sun", "Strong wind", "Thunder far away", "A rainbow", "Fog", "Puddles",
		"A starry sky", "A full moon", "Falling leaves", "Sunrise", "Sunset", "Tall grass", "Climbing trees", "Wet sand",
		"The smell of rain", "A hot afternoon", "A cold morning", "Birds singing", "Muddy paths", "Shade under a tree",
		"Clouds with funny shapes", "Waves", "Picking flowers", "Skipping stones", "A long walk", "Icicles", "Sea shells", "Echoes",
	],
	"Food": [
		"Toast", "Popcorn", "Soup", "Raw carrots", "Pickles", "Lemon", "Peas", "Cheese", "Rice", "Noodles", "Mango", "Pancakes",
		"Burnt toast", "Mushrooms", "Honey", "Garlic", "Ice cubes", "Cold pizza", "Coconut", "Peanuts", "Porridge", "Onions",
		"Chocolate cake", "Boiled eggs", "Spicy food", "Sour sweets", "Hot chocolate", "Watermelon", "Leftovers", "Breakfast in bed",
		"The last slice of cake", "Fresh bread", "Trying new food", "Salad", "Tomato sauce", "Potatoes", "Jam",
	],
	"At home": [
		"Clean sheets", "Folding clothes", "Odd socks", "Washing dishes", "A soft blanket", "A tidy desk", "A hot shower",
		"An empty fridge", "A full fridge", "Sweeping the floor", "A big pillow", "Watering plants", "Fluffy towels",
		"Making the bed", "Candle light", "A ticking clock", "Squeaky doors", "Old photos", "Opening a parcel", "Finding lost keys",
		"Fresh paint", "A quiet house", "A house full of guests", "Fridge magnets", "An open window", "Moving the furniture",
		"Fixing things", "A long bath", "Dusting", "Ironing", "A rocking chair", "A creaky floor", "Bunk beds",
	],
	"Days and time": [
		"Mondays", "Fridays", "Sunday evenings", "Early mornings", "Late nights", "Naps", "Birthdays", "The last day of school",
		"The first day of school", "The night before a trip", "Long weekends", "Waiting in line", "Being early", "Being late", "A day with no plans",
		"A busy day", "Lunch break", "Spring", "Autumn", "Summer", "Winter", "Bedtime", "The sound of an alarm", "Sleeping in", "Counting down",
	],
	"Games and fun": [
		"Board games", "Card games", "Hide and seek", "Jigsaw puzzles", "Karaoke", "Riddles", "Balloons", "Bubbles", "Fireworks",
		"Kites", "Swings", "Slides", "Roller coasters", "Magic tricks", "Face paint", "Dressing up", "Snowball fights",
		"Water fights", "Pillow fights", "Chess", "Quizzes", "Dancing", "Drawing", "Clay", "Glitter", "Stickers", "Paper planes",
		"Bouncy castles", "Treasure hunts", "Mazes", "Building a blanket tent", "Losing a game", "Winning a game", "Juggling", "Puppets",
	],
	"Out and about": [
		"Bus rides", "Train rides", "Window seats", "Escalators", "Airports", "Packing a bag", "Maps", "Getting lost",
		"Museums", "Zoos", "Libraries", "Supermarkets", "Markets", "Camping", "Tents", "Swimming pools", "Beaches", "Mountains",
		"Big cities", "Small villages", "Picnics", "Boats", "Bicycles", "Traffic lights", "Road trips", "Bridges", "Tunnels",
		"Souvenirs", "Postcards", "Playgrounds", "Ferris wheels",
	],
	"Animals": [
		"Cats", "Dogs", "Spiders", "Butterflies", "Frogs", "Bees", "Snakes", "Horses", "Ducks", "Goldfish", "Parrots", "Ants",
		"Pigeons", "Rabbits", "Turtles", "Bats", "Snails", "Goats", "Penguins", "Crabs", "Mice", "Owls", "Moths", "Monkeys", "A purring cat",
	],
	"Clothes and things": [
		"Wool sweaters", "New shoes", "Raincoats", "Umbrellas", "Hats", "Gloves", "Itchy scarves", "Pyjamas", "Socks", "Slippers",
		"Pockets", "Zips", "Buttons", "Sunglasses", "Sandals", "Backpacks", "Alarm clocks", "Pencils", "Sticky tape", "Notebooks",
		"Night lights", "Batteries", "Scissors", "Keys", "Stamps", "Old coins", "Magnets", "Bubble wrap", "Remote controls", "Ladders",
	],
	"Sounds and stories": [
		"Whistling", "Singing in the shower", "Loud music", "Silence", "Drums", "Violins", "Ghost stories", "Fairy tales",
		"Comics", "Poems", "Long films", "Sad films", "Cartoons", "Jokes", "Bad jokes", "Reading aloud", "Thick books",
		"Surprises", "Secrets", "Rumbling trains", "A clock tower", "Humming", "Old songs", "The news", "Advertisements",
	],
	"With other people": [
		"Phone calls", "Handwritten letters", "Group photos", "Big parties", "Small talk", "Giving presents", "Getting presents",
		"Family dinners", "High fives", "Sharing food", "Speeches", "Being the first to try", "Teamwork", "Saying sorry",
		"Meeting new people", "Clapping", "Waving goodbye", "Telling stories", "Helping in the kitchen", "Making a cake together",
		"Video calls", "Choosing a film together", "Teaching someone", "Making new friends",
	],
}


## A shuffled round of all things, dealt so that five in a row are of five kinds.
static func deck(rng: RandomNumberGenerator, shuffle: Callable) -> Array:
	var piles := []
	for kind: String in KINDS:
		var pile: Array = KINDS[kind].duplicate()
		shuffle.call(pile, rng)
		piles.append(pile)
	var sets := []
	while true:
		# The fullest piles first, so that none is left over with only one kind.
		piles.sort_custom(func(a: Array, b: Array) -> bool: return a.size() > b.size())
		if piles[4].is_empty():
			break
		var five := []
		for i in 5:
			five.append(piles[i].pop_back())
		shuffle.call(five, rng)
		sets.append(five)
	shuffle.call(sets, rng)
	return sets
