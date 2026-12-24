"
I look for the commands that need the fewest bits together. This is slow, and gives the smallest result.

First I collect the copies that are possible at each place. Then I go through the bytes, and keep for each place the cheapest way to get there with a copy that ends at it. What a command costs is known only when the prefix codes are made, so I guess it (see `BrotliCosts`), make the commands, and do it again with what they tell.

To find the bytes that were there before, there is a binary tree for each hash of four bytes. The last place is its root. The bytes that follow a place decide on which side of another one it is, so I meet the longest copy after few steps.
- `table`: the root for each hash.
- `smaller`, `larger`: the two branches of each place in the window. All three have the place plus 1, and 0 where nothing is.
- `known`: the places before this one are in the trees.
- `pairs`, `triples`: for two and for three bytes, the last place that has them, plus 1.

What is possible at a place:
- `matchStarts`: for each place, the first of its items in `matchLengths`, `matchDistances` and `matchWords`. The lengths go up. In `matchWords` is the length of a word of the dictionary, or 0.

The cheapest way to each place:
- `widths`: what it costs.
- `advances`, `inserts`, `distances`, `words`: the command that ends there.
- `rings`: the last four distances after it, only for the places where another command began.
- `starts`: the best places where the next command can begin, the best one first.
"
Class {
	#name : 'BrotliOptimalMatcher',
	#superclass : 'BrotliMatcher',
	#instVars : [
		'triples',
		'pairs',
		'matchStarts',
		'matchLengths',
		'matchDistances',
		'matchWords',
		'matchCount',
		'costs',
		'start',
		'size',
		'widths',
		'advances',
		'inserts',
		'distances',
		'words',
		'rings',
		'starts',
		'startCount',
		'passes',
		'smaller',
		'larger',
		'mask',
		'known',
		'wordTries',
		'wordCount'
	],
	#pools : [
		'BrotliConstants'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'path' }
BrotliOptimalMatcher >> addCommandTo: index [

	(words at: index) = 0
		ifTrue: [ commands insert: (inserts at: index) copy: (advances at: index) distance: (distances at: index) ]
		ifFalse: [
				commands
					insert: (inserts at: index)
					word: (words at: index)
					advance: (advances at: index)
					distance: (distances at: index) ]
]

{ #category : 'collecting' }
BrotliOptimalMatcher >> addCopyOf: same from: place at: position after: longest [
	"A copy cannot go from the dictionary of the user into the data. Answer the length of the longest copy."

	| length |
	length := place < prefixSize
		          ifTrue: [ same min: prefixSize - place ]
		          ifFalse: [ same ].
	length > longest ifFalse: [ ^ longest ].
	self addLength: length distance: position - place word: 0.
	^ length
]

{ #category : 'collecting' }
BrotliOptimalMatcher >> addLength: length distance: distance word: wordLength [

	matchCount = matchLengths size ifTrue: [ self makeRoomForMatches ].
	matchCount := matchCount + 1.
	matchLengths at: matchCount put: length.
	matchDistances at: matchCount put: distance.
	matchWords at: matchCount put: wordLength
]

{ #category : 'collecting' }
BrotliOptimalMatcher >> addPlacesBefore: position to: end [
	"To compare more than 128 bytes would not change the trees, but needs much time where one byte is repeated. The last places cannot be compared so far yet, so only their first bytes are known."

	known to: (position min: end - 128) - 1 do: [ :place |
			self addShort: place.
			self
				climb: place
				from: (self firstPlaceFor: place)
				after: 0
				upTo: 128
				collect: false ].
	known to: (position min: end - 3) - 1 do: [ :place | self addShort: place ]
]

{ #category : 'collecting' }
BrotliOptimalMatcher >> addShort: place [

	| fourBytes |
	fourBytes := buffer uint32AtOffset: place.
	triples at: (((fourBytes bitAnd: 16rFFFFFF) * 16r9E3779B bitShift: -14) bitAnd: 65535) + 1 put: place + 1.
	pairs at: (fourBytes bitAnd: 65535) + 1 put: place + 1
]

{ #category : 'path' }
BrotliOptimalMatcher >> addStart: place [
	"Keep it only if it is one of the best."

	| saving new index |
	saving := (widths at: place + 1) - (costs literalSums at: place + 1).
	index := startCount.
	[ index > 0 and: [ (starts at: index) saving >= saving ] ] whileTrue: [ index := index - 1 ].
	index = starts size ifTrue: [ ^ self ].
	startCount := startCount + 1 min: starts size.
	new := starts at: startCount.
	startCount to: index + 2 by: -1 do: [ :each | starts at: each put: (starts at: each - 1) ].
	starts at: index + 1 put: new.
	new setPosition: place saving: saving.
	self setRingOf: new
]

{ #category : 'collecting' }
BrotliOptimalMatcher >> climb: position from: first after: shortest upTo: limit collect: isCollecting [
	"Make this place the root of its tree. The old root and what follows it are divided: what is smaller than the bytes here goes to one side, what is larger to the other. So all copies are on the way. Near the end, where less than 128 bytes can be compared, the tree stays as it is. Only copies longer than `shortest` are collected. Answer the length of the longest one."

	| slot place longest tries isAdding smallerNode largerNode smallerSlot largerSlot smallerLength largerLength |
	slot := (((buffer uint32AtOffset: position) * 16r9E3779B bitShift: -14) bitAnd: 65535) + 1.
	place := (table at: slot) - 1.
	isAdding := limit >= 128.
	isAdding ifTrue: [
			table at: slot put: position + 1.
			known := position + 1 ].
	smallerNode := smaller.
	largerNode := larger.
	smallerSlot := largerSlot := (position bitAnd: mask) + 1.
	smallerLength := largerLength := 0.
	longest := shortest max: 3.
	tries := 64.
	[ tries > 0 and: [ place >= first and: [ place < position ] ] ] whileTrue: [
			| length node |
			length := self
				          sameAt: place
				          and: position
				          from: (smallerLength min: largerLength)
				          upTo: limit.
			(isCollecting and: [ length > longest ]) ifTrue: [
					longest := self
						           addCopyOf: length
						           from: place
						           at: position
						           after: longest ].
			node := (place bitAnd: mask) + 1.
			(length >= 128 or: [ length >= limit ]) ifTrue: [
					isAdding ifTrue: [
							smallerNode at: smallerSlot put: (smaller at: node).
							largerNode at: largerSlot put: (larger at: node) ].
					^ longest ].
			(buffer at: position + length + 1) > (buffer at: place + length + 1)
				ifTrue: [
						smallerLength := length.
						isAdding ifTrue: [ smallerNode at: smallerSlot put: place + 1 ].
						smallerNode := larger.
						smallerSlot := node.
						place := (larger at: node) - 1 ]
				ifFalse: [
						largerLength := length.
						isAdding ifTrue: [ largerNode at: largerSlot put: place + 1 ].
						largerNode := smaller.
						largerSlot := node.
						place := (smaller at: node) - 1 ].
			tries := tries - 1 ].
	isAdding ifTrue: [
			smallerNode at: smallerSlot put: 0.
			largerNode at: largerSlot put: 0 ].
	^ longest
]

{ #category : 'collecting' }
BrotliOptimalMatcher >> collectAt: position to: end [
	"Answer the length of the longest copy."

	| first longest fourBytes |
	first := self firstPlaceFor: position.
	fourBytes := buffer uint32AtOffset: position.
	longest := self
		           collectShort: (pairs at: (fourBytes bitAnd: 65535) + 1) - 1
		           at: position
		           from: first
		           after: 1
		           upTo: end - position.
	longest := self
		           collectShort: (triples at: (((fourBytes bitAnd: 16rFFFFFF) * 16r9E3779B bitShift: -14) bitAnd: 65535) + 1) - 1
		           at: position
		           from: first
		           after: longest
		           upTo: end - position.
	self addShort: position.
	longest := self
		           climb: position
		           from: first
		           after: longest
		           upTo: end - position
		           collect: true.
	(finder isNotNil and: [ longest < 24 ]) ifTrue: [ self collectWordsAt: position after: longest upTo: end - position ].
	^ longest
]

{ #category : 'collecting' }
BrotliOptimalMatcher >> collectShort: place at: position from: first after: longest upTo: limit [
	"Two or three bytes, or more of them near the end, where the trees do not help. Answer the length of the longest copy."

	| length |
	(place >= first and: [ place < position ]) ifFalse: [ ^ longest ].
	length := self lengthAt: place and: position upTo: (limit < 128
			           ifTrue: [ limit ]
			           ifFalse: [ 3 ]).
	length > longest ifFalse: [ ^ longest ].
	self addLength: length distance: position - place word: 0.
	^ length
]

{ #category : 'collecting' }
BrotliOptimalMatcher >> collectTo: end [

	| position limit |
	matchStarts := WordArray new: size + 1.
	matchCount := 0.
	limit := end - 4.
	"The last places of the block before could not be compared far enough then."
	self addPlacesBefore: start to: end.
	position := start.
	[ position < end ] whileTrue: [
			| next longest |
			matchStarts at: position - start + 1 put: matchCount + 1.
			next := position + 1.
			position <= limit ifTrue: [
					longest := self collectAt: position to: end.
					longest >= 128 ifTrue: [
							next := position + longest.
							self keepOnlyLast: position.
							self addPlacesBefore: next to: end ] ].
			position + 1 to: next - 1 do: [ :place | matchStarts at: place - start + 1 put: matchCount + 1 ].
			position := next ].
	matchStarts at: size + 1 put: matchCount + 1
]

{ #category : 'collecting' }
BrotliOptimalMatcher >> collectWordsAt: position after: longest upTo: limit [
	"Where few words were found, the data is not text, and it is not worth to go on."

	| found |
	wordCount < (wordTries bitShift: -7) ifTrue: [ ^ self ].
	wordTries := wordTries + 1.
	finder
		findAllAt: position
		in: buffer
		upTo: limit
		after: (self largestDistanceAt: position).
	found := false.
	longest + 1 to: finder longest do: [ :length |
			(finder distances at: length) > 0 ifTrue: [
					found := true.
					self addLength: length distance: (finder distances at: length) word: (finder wordLengths at: length) ] ].
	found ifTrue: [ wordCount := wordCount + 1 ]
]

{ #category : 'path' }
BrotliOptimalMatcher >> extendFrom: place [
	"Try the commands whose copy begins here. Answer how many bytes to go on."

	| literalSum least longest width |
	literalSum := costs literalSums at: place + 1.
	"Shorter copies would end where a cheaper way ends already."
	least := 2.
	width := (starts at: 1) saving + literalSum.
	[ place + least <= size and: [ (widths at: place + least + 1) <= width ] ] whileTrue: [ least := least + 1 ].
	place + least > size ifTrue: [ ^ 1 ].
	longest := 1.
	1 to: startCount do: [ :index |
			| from insert row length |
			from := starts at: index.
			insert := place - from position.
			width := from saving + literalSum.
			row := (BrotliCommands insertCodeOf: insert) * 24.
			length := self
				          tryDistances: from distances
				          at: place
				          from: least
				          insert: insert
				          width: width
				          row: row.
			length := self
				          tryMatchesAt: place
				          from: length + 1
				          insert: insert
				          width: width
				          row: row.
			longest := longest max: length ].
	^ longest >= 128
		  ifTrue: [ longest ]
		  ifFalse: [ 1 ]
]

{ #category : 'matching' }
BrotliOptimalMatcher >> findFrom: first to: end [

	start := first.
	size := end - first.
	commands begin.
	self makeRoomFor: end.
	self collectTo: end.
	costs guessFor: buffer from: first to: end.
	self findPath.
	passes - 1 timesRepeat: [
			costs
				learnFrom: commands
				in: buffer
				from: first
				to: end.
			commands forgetCommands.
			self findPath ]
]

{ #category : 'path' }
BrotliOptimalMatcher >> findPath [

	| place |
	widths := Array new: size + 1 withAll: SmallInteger maxVal.
	advances := WordArray new: size + 1.
	inserts := WordArray new: size + 1.
	distances := WordArray new: size + 1.
	words := ByteArray new: size + 1.
	rings := WordArray new: (size + 1) * 4.
	startCount := 0.
	widths at: 1 put: 0.
	place := 0.
	[ place < size ] whileTrue: [
			(widths at: place + 1) < (SmallInteger maxVal) ifTrue: [ self addStart: place ].
			place := place + (self extendFrom: place) ].
	self makeCommands
]

{ #category : 'initialization' }
BrotliOptimalMatcher >> initialize [

	super initialize.
	table := WordArray new: 65536.
	triples := WordArray new: 65536.
	pairs := WordArray new: 65536.
	smaller := WordArray new: 1024.
	larger := WordArray new: 1024.
	mask := 1023.
	known := wordTries := wordCount := 0.
	passes := 2.
	matchLengths := WordArray new: 1024.
	matchDistances := WordArray new: 1024.
	matchWords := ByteArray new: 1024.
	costs := BrotliCosts new.
	starts := (1 to: 2) collect: [ :each | BrotliPathStart new ]
]

{ #category : 'collecting' }
BrotliOptimalMatcher >> keepOnlyLast: position [
	"A very long copy is taken for sure. The other ones for the same place, and the places inside, would only take time."

	| first |
	first := matchStarts at: position - start + 1.
	matchLengths at: first put: (matchLengths at: matchCount).
	matchDistances at: first put: (matchDistances at: matchCount).
	matchWords at: first put: (matchWords at: matchCount).
	matchCount := first
]

{ #category : 'path' }
BrotliOptimalMatcher >> lastPlace [
	"The end of the last copy. After it can be literals."

	| best width |
	best := starts at: 1.
	width := best saving + (costs literalSums at: size + 1)
	         + (costs commandCosts at: (BrotliCommands insertCodeOf: size - best position) * 24 + 3).
	^ width < (widths at: size + 1)
		  ifTrue: [ best position ]
		  ifFalse: [ size ]
]

{ #category : 'path' }
BrotliOptimalMatcher >> makeCommands [
	"Go back from the end to find the places, and then make the commands from the beginning."

	| places place |
	places := OrderedCollection new.
	place := self lastPlace.
	place < size ifTrue: [ places addFirst: size ].
	[ place > 0 ] whileTrue: [
			places addFirst: place.
			place := place - (advances at: place + 1) - (inserts at: place + 1) ].
	place := self lastPlace.
	places do: [ :each |
			each > place
				ifTrue: [ commands insert: size - place ]
				ifFalse: [ self addCommandTo: each + 1 ] ]
]

{ #category : 'private' }
BrotliOptimalMatcher >> makeRoomFor: count [

	| room grow |
	room := self roomFor: count.
	room <= smaller size ifTrue: [ ^ self ].
	grow := [ :places |
		        (WordArray new: room)
			        replaceFrom: 1
			        to: places size
			        with: places
			        startingAt: 1;
			        yourself ].
	smaller := grow value: smaller.
	larger := grow value: larger.
	mask := room - 1
]

{ #category : 'collecting' }
BrotliOptimalMatcher >> makeRoomForMatches [

	| grow |
	grow := [ :array |
		          (array class new: array size * 2)
			          replaceFrom: 1
			          to: array size
			          with: array
			          startingAt: 1;
			          yourself ].
	matchLengths := grow value: matchLengths.
	matchDistances := grow value: matchDistances.
	matchWords := grow value: matchWords
]

{ #category : 'matching' }
BrotliOptimalMatcher >> moveBy: count [

	super moveBy: count.
	{
		triples.
		pairs.
		smaller.
		larger } do: [ :places | self move: places by: count ].
	known := known - count
]

{ #category : 'accessing' }
BrotliOptimalMatcher >> passes: anInteger [

	passes := anInteger
]

{ #category : 'path' }
BrotliOptimalMatcher >> reach: place from: least to: longest insert: insert distance: distance width: width row: row [
	"All lengths that are possible with this distance. Of the long ones, only the whole length is worth the time."

	| commandCosts |
	commandCosts := costs commandCosts.
	least to: (longest min: 40) do: [ :length |
			| all index |
			all := width + (commandCosts at: row + (CopyCodes at: length + 1) + 1).
			index := place + length + 1.
			all < (widths at: index) ifTrue: [
					widths at: index put: all.
					advances at: index put: length.
					inserts at: index put: insert.
					distances at: index put: distance.
					words at: index put: 0 ] ].
	longest > 40 ifFalse: [ ^ self ].
	self
		reach: place + longest
		width: width + (commandCosts at: row + (BrotliCommands copyCodeOf: longest) + 1)
		advance: longest
		insert: insert
		distance: distance
		word: 0
]

{ #category : 'path' }
BrotliOptimalMatcher >> reach: place width: width advance: advance insert: insert distance: distance word: wordLength [

	| index |
	index := place + 1.
	width < (widths at: index) ifFalse: [ ^ self ].
	widths at: index put: width.
	advances at: index put: advance.
	inserts at: index put: insert.
	distances at: index put: distance.
	words at: index put: wordLength
]

{ #category : 'path' }
BrotliOptimalMatcher >> setRingOf: aStart [
	"The last four distances are those of the command before, and its own."

	| place last second third fourth |
	place := aStart position.
	place = 0
		ifTrue: [
				last := commands last.
				second := commands second.
				third := commands third.
				fourth := commands fourth ]
		ifFalse: [
				| before distance |
				before := (place - (advances at: place + 1) - (inserts at: place + 1)) * 4.
				last := rings at: before + 1.
				second := rings at: before + 2.
				third := rings at: before + 3.
				fourth := rings at: before + 4.
				distance := distances at: place + 1.
				((words at: place + 1) > 0 or: [ distance = last ]) ifFalse: [
						fourth := third.
						third := second.
						second := last.
						last := distance ] ].
	rings
		at: place * 4 + 1 put: last;
		at: place * 4 + 2 put: second;
		at: place * 4 + 3 put: third;
		at: place * 4 + 4 put: fourth.
	aStart
		setLast: last
		second: second
		third: third
		fourth: fourth
]

{ #category : 'path' }
BrotliOptimalMatcher >> tryDistances: someDistances at: place from: least insert: insert width: width row: row [
	"Answer the length of the longest copy."

	| position longest first limit |
	position := start + place.
	longest := least - 1.
	first := self firstPlaceFor: position.
	limit := size - place.
	1 to: someDistances size do: [ :index |
			| distance from |
			distance := someDistances at: index.
			from := position - distance.
			(distance > 0 and: [
				 from >= first and: [ longest < limit and: [ (buffer at: from + longest + 1) = (buffer at: position + longest + 1) ] ] ])
				ifTrue: [
						| length |
						length := self lengthAt: from and: position upTo: limit.
						length > longest ifTrue: [
								index = 1
									ifTrue: [
											self
												reach: place
												from: longest + 1
												to: length
												insert: insert
												distance: distance
												width: width
												row: row + 576 ]
									ifFalse: [
											self
												reach: place
												from: longest + 1
												to: length
												insert: insert
												distance: distance
												width: width + (costs distanceCosts at: index)
												row: row ].
								longest := length ] ] ].
	^ longest
]

{ #category : 'path' }
BrotliOptimalMatcher >> tryMatchesAt: place from: least insert: insert width: width row: row [
	"Answer the length of the longest copy."

	| longest |
	longest := least - 1.
	(matchStarts at: place + 1) to: (matchStarts at: place + 2) - 1 do: [ :index |
			| length |
			length := matchLengths at: index.
			length > longest ifTrue: [
					| distance wordLength all |
					distance := matchDistances at: index.
					wordLength := matchWords at: index.
					all := width + (costs distanceCosts at: (BrotliCommands distanceSymbolOf: distance + 15) + 1).
					wordLength = 0
						ifTrue: [
								self
									reach: place
									from: longest + 1
									to: length
									insert: insert
									distance: distance
									width: all
									row: row.
								longest := length ]
						ifFalse: [
								self
									reach: place + length
									width: all + (costs commandCosts at: row + (CopyCodes at: wordLength + 1) + 1)
									advance: length
									insert: insert
									distance: distance
									word: wordLength ] ] ].
	^ longest
]
