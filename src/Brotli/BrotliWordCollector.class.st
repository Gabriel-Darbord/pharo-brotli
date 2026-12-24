"
I find not only the best word, but for each length the word with the smallest distance.

- `distances`, `wordLengths`: for each number of bytes, the distance of the word that gives them and its own length. A distance of 0 says that there is none.
- `longest`: the last item that is used.
"
Class {
	#name : 'BrotliWordCollector',
	#superclass : 'BrotliWordFinder',
	#instVars : [
		'distances',
		'wordLengths',
		'longest'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'accessing' }
BrotliWordCollector >> distances [

	^ distances
]

{ #category : 'finding' }
BrotliWordCollector >> findAllAt: position in: aByteArray upTo: limit after: distance [

	1 to: longest do: [ :length | distances at: length put: 0 ].
	longest := 0.
	self
		findAt: position
		in: aByteArray
		upTo: limit
		after: distance
		betterThan: 0
]

{ #category : 'initialization' }
BrotliWordCollector >> initialize [

	super initialize.
	distances := Array new: 64 withAll: 0.
	wordLengths := Array new: 64 withAll: 0.
	longest := 0
]

{ #category : 'accessing' }
BrotliWordCollector >> longest [

	^ longest
]

{ #category : 'private' }
BrotliWordCollector >> try: entry number: number length: length [

	| wordLength distance |
	wordLength := entry bitAnd: 31.
	distance := base + (entry bitShift: -5) + (number bitShift: (words widthOfLength: wordLength)).
	((distances at: length) = 0 or: [ distance < (distances at: length) ]) ifFalse: [ ^ self ].
	distances at: length put: distance.
	wordLengths at: length put: wordLength.
	longest := longest max: length
]

{ #category : 'accessing' }
BrotliWordCollector >> wordLengths [

	^ wordLengths
]
