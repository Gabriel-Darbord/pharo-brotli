"
I look at several places with the same four bytes, and choose the best one: a long copy from a near place. Before I take it, I look if the next byte begins a better copy (this is known as lazy matching).

- `table`: for each hash, the last place that has it.
- `previous`: for each place, the one before it with the same hash. It has an item for each place in the window.
- `known`: the places before this one are in both tables.
- `depth`: how many places I look at.
- `finder`: finds words of the built-in dictionary. Nil if nobody asks for them.
"
Class {
	#name : 'BrotliChainMatcher',
	#superclass : 'BrotliMatcher',
	#instVars : [
		'previous',
		'mask',
		'known',
		'depth',
		'bestLength',
		'bestDistance',
		'bestScore',
		'finder',
		'wordTries',
		'wordCount',
		'bestWordLength'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'private' }
BrotliChainMatcher >> addCopyAfter: literalCount [

	bestWordLength = 0
		ifTrue: [ commands insert: literalCount copy: bestLength distance: bestDistance ]
		ifFalse: [
				commands
					insert: literalCount
					word: bestWordLength
					advance: bestLength
					distance: bestDistance ]
]

{ #category : 'private' }
BrotliChainMatcher >> addPlacesBefore: position [

	known to: position - 1 do: [ :place |
			| slot |
			slot := (((buffer uint32AtOffset: place) * 16r9E3779B bitShift: -14) bitAnd: 65535) + 1.
			previous at: (place bitAnd: mask) + 1 put: (table at: slot).
			table at: slot put: place ].
	known := known max: position
]

{ #category : 'accessing' }
BrotliChainMatcher >> depth: anInteger [

	depth := anInteger
]

{ #category : 'private' }
BrotliChainMatcher >> findAt: position to: end [
	"Set the best copy to this place. Its length is 0 if there is none that is worth it."

	| first limit |
	bestLength := bestWordLength := 0.
	bestScore := 2020.
	first := self firstPlaceFor: position.
	limit := end - position.
	self
		try: commands last
		score: 1935
		at: position
		from: first
		upTo: limit;
		try: commands second
		score: 1885
		at: position
		from: first
		upTo: limit;
		try: commands third
		score: 1885
		at: position
		from: first
		upTo: limit;
		try: commands fourth
		score: 1880
		at: position
		from: first
		upTo: limit;
		followChainAt: position from: first upTo: limit.
	(finder isNotNil and: [ bestLength < 12 ]) ifTrue: [ self findWordAt: position upTo: limit ]
]

{ #category : 'matching' }
BrotliChainMatcher >> findFrom: start to: end [

	| position literals limit misses |
	commands begin.
	self makeRoomFor: end.
	position := literals := start.
	misses := 0.
	limit := end - 4.
	self addPlacesBefore: (start min: limit).
	[ position <= limit ] whileTrue: [
			self addPlacesBefore: position.
			self findAt: position to: end.
			bestLength > 0
				ifTrue: [
						position := self lookAheadFrom: position to: end.
						self addCopyAfter: position - literals.
						position := position + bestLength.
						self addPlacesBefore: (position min: limit + 1).
						literals := position.
						misses := 0 ]
				ifFalse: [
						misses := misses + 1.
						position := position + 1 + (misses bitShift: -9) ] ].
	literals < end ifTrue: [ commands insert: end - literals ]
]

{ #category : 'private' }
BrotliChainMatcher >> findWordAt: position upTo: limit [
	"Where few words were found, the data is not text, and it is not worth to go on."

	wordCount < (wordTries bitShift: -7) ifTrue: [ ^ self ].
	wordTries := wordTries + 1.
	(finder
		 findAt: position
		 in: buffer
		 upTo: limit
		 after: (self largestDistanceAt: position)
		 betterThan: bestScore) ifFalse: [ ^ self ].
	wordCount := wordCount + 1.
	bestLength := finder bestLength.
	bestWordLength := finder bestWordLength.
	bestDistance := finder bestDistance.
	bestScore := finder bestScore
]

{ #category : 'accessing' }
BrotliChainMatcher >> finder: aBrotliWordFinder [
	"Look for words of the built-in dictionary too."

	finder := aBrotliWordFinder
]

{ #category : 'private' }
BrotliChainMatcher >> followChainAt: position from: first upTo: limit [

	| place tries |
	place := table at: (((buffer uint32AtOffset: position) * 16r9E3779B bitShift: -14) bitAnd: 65535) + 1.
	place < position ifFalse: [ ^ self ].
	tries := depth.
	[ tries > 0 and: [ place >= first ] ] whileTrue: [
			| next |
			(bestLength < limit and: [ (buffer at: place + bestLength + 1) = (buffer at: position + bestLength + 1) ]) ifTrue: [
					| length score |
					length := self lengthAt: place and: position upTo: limit.
					length > 3 ifTrue: [
							score := length * 135 + 1920 - (30 * ((position - place) highBit - 1)).
							score > bestScore ifTrue: [
									bestScore := score.
									bestLength := length.
									bestDistance := position - place ] ] ].
			next := previous at: (place bitAnd: mask) + 1.
			place := next < place
				         ifTrue: [ next ]
				         ifFalse: [ -1 ].
			tries := tries - 1 ]
]

{ #category : 'initialization' }
BrotliChainMatcher >> initialize [

	super initialize.
	table := WordArray new: 65536.
	previous := WordArray new: 1024.
	mask := 1023.
	known := 0.
	depth := 16.
	wordTries := wordCount := 0
]

{ #category : 'private' }
BrotliChainMatcher >> lookAheadFrom: position to: end [
	"Answer the place where the best copy begins. It is worth to wait for one more byte only if the copy there is much better."

	| length distance score next wordLength |
	next := position.
	[
		length := bestLength.
		distance := bestDistance.
		score := bestScore.
		wordLength := bestWordLength.
		next := next + 1.
		next + 4 <= end and: [
				self addPlacesBefore: next.
				self findAt: next to: end.
				bestScore >= (score + 175) and: [ next - position < 4 ] ] ] whileTrue.
	bestLength := length.
	bestDistance := distance.
	bestWordLength := wordLength.
	^ next - 1
]

{ #category : 'private' }
BrotliChainMatcher >> makeRoomFor: count [
	"A window has `2^n - 16` bytes, so that 2^n items are enough for any data."

	| size larger |
	size := 1 bitShift: ((count min: window) - 1) highBit.
	size <= previous size ifTrue: [ ^ self ].
	larger := WordArray new: size.
	larger
		replaceFrom: 1
		to: previous size
		with: previous
		startingAt: 1.
	previous := larger.
	mask := size - 1
]

{ #category : 'matching' }
BrotliChainMatcher >> moveBy: count [

	super moveBy: count.
	self move: previous by: count.
	known := known - count
]

{ #category : 'private' }
BrotliChainMatcher >> try: distance score: base at: position from: first upTo: limit [
	"A distance that was there before needs few bits."

	| place length score |
	place := position - distance.
	place < first ifTrue: [ ^ self ].
	(bestLength < limit and: [ (buffer at: place + bestLength + 1) = (buffer at: position + bestLength + 1) ]) ifFalse: [ ^ self ].
	length := self lengthAt: place and: position upTo: limit.
	length > 2 ifFalse: [ ^ self ].
	score := length * 135 + base.
	score > bestScore ifTrue: [
			bestScore := score.
			bestLength := length.
			bestDistance := distance ]
]
