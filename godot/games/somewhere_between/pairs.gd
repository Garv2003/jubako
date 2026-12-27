extends RefCounted
## Two opposites, for the two ends of the line. Nearly anything can be placed
## between them, and none of them judges a person.

const LIST := [
	["Quiet", "Loud"], ["Cold", "Hot"], ["Slow", "Fast"], ["Soft", "Hard"], ["Tiny", "Huge"], ["Light", "Heavy"],
	["Cheap", "Expensive"], ["Boring", "Exciting"], ["Easy to do", "Hard to do"], ["Old-fashioned", "Modern"], ["Common", "Rare"], ["Safe", "Risky"],
	["Dry", "Wet"], ["Smooth", "Rough"], ["Sweet", "Sour"], ["Simple", "Complicated"], ["Dark", "Bright"], ["Short", "Long"],
	["Thin", "Thick"], ["Useless", "Useful"], ["Tidy", "Messy"], ["Calm", "Wild"], ["Silly", "Serious"], ["For children", "For adults"],
	["For mornings", "For evenings"], ["For summer", "For winter"], ["Lasts a second", "Lasts for years"], ["Indoors", "Outdoors"], ["Smells bad", "Smells good"], ["Ordinary", "Magical"],
	["Easy to lose", "Hard to lose"], ["Breaks easily", "Never breaks"], ["Not scary", "Very scary"], ["Alone", "In a crowd"], ["Snack", "Big meal"], ["Mild", "Spicy"],
	["Crunchy", "Soft to bite"], ["Eaten with hands", "Eaten with a spoon"], ["Bad present", "Great present"], ["Needs no skill", "Needs great skill"], ["Quick to learn", "Slow to learn"], ["Plain", "Fancy"],
	["Round", "Pointed"], ["Straight", "Curly"], ["Bends easily", "Never bends"], ["Sinks", "Floats"], ["Stays still", "Always moving"], ["Near the ground", "High in the sky"],
	["Natural", "Made by people"], ["Works alone", "Needs a team"], ["Happens every day", "Once in a life"], ["Easy to draw", "Hard to draw"], ["Easy to spell", "Hard to spell"], ["Easy to clean", "Hard to clean"],
	["Easy to carry", "Hard to carry"], ["Easy to hide", "Hard to hide"], ["Easy to forget", "Easy to remember"], ["Easy to explain", "Hard to explain"], ["Easy to wake from", "Hard to wake from"], ["Easy to share", "Hard to share"],
	["Weak", "Strong"], ["Shy animal", "Bold animal"], ["Bad pet", "Good pet"], ["Gentle animal", "Fierce animal"], ["Sleepy animal", "Busy animal"], ["Dull colours", "Bright colours"],
	["Smooth ride", "Bumpy ride"], ["Slow journey", "Quick journey"], ["Close to home", "Far away"], ["Small town", "Big city"], ["Bad for a picnic", "Good for a picnic"], ["Bad on a boat", "Good on a boat"],
	["Bad in the rain", "Good in the rain"], ["Bad in space", "Good in space"], ["Little help", "Great help"], ["Rarely used", "Used all the time"], ["Few people like it", "Everybody likes it"], ["Unlucky", "Lucky"],
	["Small problem", "Big problem"], ["Small surprise", "Big surprise"], ["Small mistake", "Big mistake"], ["Small sound", "Big sound"], ["Bad excuse", "Good excuse"], ["Bad hiding place", "Good hiding place"],
	["Bad superpower", "Great superpower"], ["Bad name for a dog", "Good name for a dog"], ["Bad pizza topping", "Good pizza topping"], ["Bad song for dancing", "Good song for dancing"], ["Bad job for a robot", "Good job for a robot"], ["Bad thing to sit on", "Good thing to sit on"],
	["Quiet hobby", "Noisy hobby"], ["Cheap hobby", "Costly hobby"], ["Game of luck", "Game of skill"], ["Slow sport", "Fast sport"], ["Not a sport", "A real sport"], ["Not a sandwich", "A real sandwich"],
	["Work", "Play"], ["Past", "Future"], ["Real", "Made up"], ["Land", "Sea"], ["Empty", "Full"], ["Hidden", "Easy to see"],
	["Slippery", "Sticky"], ["Private", "Public"], ["Polite", "Rude"], ["Funny", "Sad"], ["Relaxing", "Tiring"], ["Fresh", "Stale"],
	["Learnt at home", "Learnt at school"], ["Said in a whisper", "Said in a shout"], ["Done in a minute", "Done in a year"], ["Costs nothing", "Costs a fortune"], ["Never late", "Always late"], ["Seen by day", "Seen by night"],
	["Better small", "Better big"], ["Better cold", "Better hot"], ["Better new", "Better old"], ["Better alone", "Better together"], ["Better slow", "Better fast"], ["Better plain", "Better with sauce"],
	["Needs no battery", "Needs much power"], ["Needs no plan", "Needs a careful plan"], ["Tastes bad", "Tastes great"], ["Seen in real life", "Seen in films"], ["Known by few", "Known by all"], ["Grows slowly", "Grows fast"],
]
