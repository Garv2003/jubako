extends RefCounted
## Words to describe or act out, known to a ten-year-old and to people who learnt
## English later. Easy ones can be shown with the hands, middle ones take a
## sentence, tricky ones are ideas and need a good example.
## Held High and Word by Word draw from the same three decks.

const EASY := [
	"Cat", "Dog", "Elephant", "Monkey", "Snake", "Frog", "Horse", "Rabbit", "Lion", "Duck", "Penguin", "Crocodile",
	"Butterfly", "Spider", "Fish", "Cow", "Chicken", "Mouse", "Bear", "Owl", "Kangaroo", "Giraffe", "Camel", "Bee",
	"Banana", "Pizza", "Ice cream", "Egg", "Soup", "Cake", "Lemon", "Apple", "Popcorn", "Noodles", "Sandwich", "Onion",
	"Milk", "Mango", "Coconut", "Honey", "Rice", "Bread", "Butter", "Orange", "Carrot", "Chocolate", "Water", "Tea",
	"Bed", "Chair", "Table", "Door", "Window", "Clock", "Lamp", "Key", "Mirror", "Spoon", "Knife", "Cup",
	"Pillow", "Blanket", "Broom", "Bucket", "Soap", "Towel", "Fan", "Candle", "Telephone", "Television", "Fridge", "Stairs",
	"Umbrella", "Hat", "Shoes", "Gloves", "Glasses", "Socks", "Watch", "Coat", "Crown", "Bag", "Button", "Pocket",
	"Bus", "Train", "Boat", "Bicycle", "Plane", "Car", "Rocket", "Truck", "Helicopter", "Motorbike", "Tractor", "Wheel",
	"Sun", "Moon", "Star", "Rain", "Snow", "Wind", "Tree", "Flower", "River", "Mountain", "Beach", "Cloud",
	"Ball", "Kite", "Balloon", "Doll", "Drum", "Guitar", "Piano", "Swing", "Slide", "Robot", "Puzzle", "Whistle",
	"Swimming", "Sleeping", "Dancing", "Singing", "Reading", "Painting", "Running", "Jumping", "Cooking", "Crying", "Laughing", "Climbing",
	"Football", "Cricket", "Tennis", "Hide and seek", "King", "Queen", "Baby", "Doctor", "Teacher", "Pirate", "Clown", "Farmer",
	"Hammer", "Ladder", "Rope", "Box", "Pencil", "Book", "Scissors", "Paper", "Money", "Camera", "Bell", "Flag",
]
const MIDDLE := [
	"Birthday party", "Picnic", "Traffic jam", "Wedding", "School bus", "Lost keys", "Sandcastle", "Snowball fight", "Treasure map", "Photo album", "Alarm clock", "Bedtime story",
	"Volcano", "Desert", "Island", "Jungle", "Waterfall", "Earthquake", "Thunderstorm", "Rainbow", "Shadow", "Cave", "Iceberg", "Sunset",
	"Library", "Hospital", "Airport", "Museum", "Cinema", "Restaurant", "Supermarket", "Playground", "Zoo", "Circus", "Castle", "Lighthouse",
	"Astronaut", "Detective", "Firefighter", "Magician", "Dentist", "Pilot", "Gardener", "Bus driver", "Tailor", "Baker", "Waiter", "Judge",
	"Octopus", "Dolphin", "Peacock", "Dinosaur", "Dragon", "Parrot", "Hedgehog", "Squirrel", "Bat", "Whale", "Ostrich", "Tortoise",
	"Magnet", "Compass", "Calendar", "Microscope", "Telescope", "Parachute", "Trampoline", "Revolving door", "Escalator", "Washing machine", "Vacuum cleaner", "Sewing machine",
	"Passport", "Suitcase", "Ticket", "Postcard", "Envelope", "Stamp", "Newspaper", "Diary", "Dictionary", "Menu", "Receipt", "Map",
	"Pancake", "Salad", "Lollipop", "Barbecue", "Peanut butter", "Hot chocolate", "Chewing gum", "Breakfast", "Recipe", "Leftovers", "Pepper", "Toast",
	"Snoring", "Sneezing", "Whispering", "Juggling", "Fishing", "Camping", "Skating", "Skiing", "Shopping", "Yawning", "Tiptoeing", "Gardening",
	"Chess", "Relay race", "Musical chairs", "Tug of war", "Goalkeeper", "Referee", "Finish line", "Gold medal", "Trophy", "Penalty kick", "Marathon", "Scoreboard",
	"Ghost", "Mermaid", "Giant", "Wizard", "Superhero", "Alien", "Time machine", "Magic carpet", "Secret door", "Haunted house", "Buried treasure", "Flying saucer",
	"Scarecrow", "Spider web", "Bird's nest", "Beehive", "Fire engine", "Submarine", "Hot air balloon", "Roller coaster", "Merry-go-round", "Traffic light", "Crossroads", "Speed bump",
	"Toothpaste", "Bubble bath", "Sunglasses", "Raincoat", "Slippers", "Shoelace", "Handkerchief", "Earring", "Backpack", "Wallet", "Perfume", "Uniform",
]
const TRICKY := [
	"Secret", "Surprise", "Luck", "Promise", "Memory", "Dream", "Idea", "Mistake", "Excuse", "Rumour", "Habit", "Goal",
	"Friendship", "Kindness", "Patience", "Courage", "Honesty", "Jealousy", "Boredom", "Curiosity", "Pride", "Trust", "Hope", "Freedom",
	"Yesterday", "Weekend", "Midnight", "Holiday", "Century", "Future", "Childhood", "Deadline", "Monday morning", "Rush hour", "Half an hour", "Leap year",
	"Gravity", "Electricity", "Echo", "Reflection", "Temperature", "Energy", "Silence", "Speed", "Weight", "Balance", "Distance", "Smell",
	"Advice", "Argument", "Compliment", "Apology", "Joke", "Gossip", "Riddle", "Nickname", "Accent", "Password", "Signature", "Translation",
	"Discount", "Bargain", "Savings", "Pocket money", "Waiting in line", "Refund", "Price", "Borrowing", "Rent", "Bill", "Swap", "Gift",
	"Audience", "Applause", "Rehearsal", "Interview", "Meeting", "Neighbour", "Stranger", "Volunteer", "Champion", "Beginner", "Expert", "Boss",
	"Recycling", "Pollution", "Weather forecast", "Season", "Drought", "Flood", "Harvest", "Wildlife", "Sunrise", "Horizon", "Planet", "Climate",
	"Homework", "Exam", "Spelling test", "Graduation", "Science", "History", "Alphabet", "Question", "Answer", "Certificate", "Reward", "Rule",
	"Instructions", "Shortcut", "Emergency", "Accident", "Adventure", "Journey", "Souvenir", "Jet lag", "Homesick", "Packing", "Landmark", "Delay",
	"Teamwork", "Competition", "Rematch", "Victory", "Cheating", "Prize", "Record", "Practice", "Half-time", "Warm-up", "Training", "Strategy",
	"Daydreaming", "Pretending", "Forgetting", "Guessing", "Complaining", "Multitasking", "Showing off", "Changing your mind", "Running late", "Losing your voice", "Holding your breath", "Getting lost",
	"Internet", "Email", "Battery", "Screenshot", "Video call", "Wrong number", "Search engine", "Typing", "Online shopping", "Loading", "Website", "Headline",
]
