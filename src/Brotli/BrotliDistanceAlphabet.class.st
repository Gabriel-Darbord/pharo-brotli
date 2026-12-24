"
I am the alphabet of the distances in one meta-block (RFC 7932, section 4).

	(BrotliDistanceAlphabet postfixWidth: 0 directCount: 0 isLarge: false) size. ""64""

The first 16 symbols are for distances that were used before. The next `directCount` symbols are the distances from 1 on. Each symbol after them is for a range: it has a first distance in `bases`, and a number of more bits in `widths`. The distance is `base + (more bits << postfixWidth)`.

With large windows (RFC 9841) there are more ranges. `size` counts all symbols that the format names, and `limit` only those whose distances a reader accepts. In normal data both are the same.
"
Class {
	#name : 'BrotliDistanceAlphabet',
	#superclass : 'Object',
	#instVars : [
		'postfixWidth',
		'directCount',
		'isLarge',
		'size',
		'bases',
		'widths'
	],
	#category : 'Brotli-Base',
	#package : 'Brotli',
	#tag : 'Base'
}

{ #category : 'accessing' }
BrotliDistanceAlphabet class >> maximumDistance [
	"No reader accepts a longer distance, not even with a large window."

	^ 16r7FFFFFFC
]

{ #category : 'instance creation' }
BrotliDistanceAlphabet class >> postfixWidth: anInteger directCount: anotherInteger isLarge: aBoolean [

	^ self new setPostfixWidth: anInteger directCount: anotherInteger isLarge: aBoolean
]

{ #category : 'accessing' }
BrotliDistanceAlphabet >> bases [
	"The first distance of each symbol from symbol 16 on."

	^ bases
]

{ #category : 'accessing' }
BrotliDistanceAlphabet >> directCount [

	^ directCount
]

{ #category : 'initialization' }
BrotliDistanceAlphabet >> fillRanges [

	| width half |
	bases := OrderedCollection withAll: (1 to: directCount).
	widths := OrderedCollection withAll: (Array new: directCount withAll: 0).
	width := 1.
	half := 0.
	[ bases size + 16 < size and: [ (self lastDistanceOfWidth: width half: half) <= self class maximumDistance ] ] whileTrue: [
			| base |
			base := (self firstOffsetOfWidth: width half: half) + directCount + 1.
			0 to: (1 bitShift: postfixWidth) - 1 do: [ :postfix |
					bases add: base + postfix.
					widths add: width ].
			width := width + half.
			half := 1 - half ].
	bases := bases asArray.
	widths := widths asArray
]

{ #category : 'private' }
BrotliDistanceAlphabet >> firstOffsetOfWidth: width half: half [

	^ (2 + half bitShift: width) - 4 bitShift: postfixWidth
]

{ #category : 'testing' }
BrotliDistanceAlphabet >> hasPostfixWidth: anInteger directCount: anotherInteger [

	^ postfixWidth = anInteger and: [ directCount = anotherInteger ]
]

{ #category : 'private' }
BrotliDistanceAlphabet >> lastDistanceOfWidth: width half: half [

	^ (self firstOffsetOfWidth: width half: half) + (1 bitShift: width + postfixWidth) + directCount
]

{ #category : 'accessing' }
BrotliDistanceAlphabet >> limit [

	^ bases size + 16
]

{ #category : 'accessing' }
BrotliDistanceAlphabet >> postfixWidth [

	^ postfixWidth
]

{ #category : 'initialization' }
BrotliDistanceAlphabet >> setPostfixWidth: anInteger directCount: anotherInteger isLarge: aBoolean [

	postfixWidth := anInteger.
	directCount := anotherInteger.
	isLarge := aBoolean.
	size := 16 + directCount + ((isLarge
		          ifTrue: [ 62 ]
		          ifFalse: [ 24 ]) bitShift: postfixWidth + 1).
	self fillRanges
]

{ #category : 'accessing' }
BrotliDistanceAlphabet >> size [

	^ size
]

{ #category : 'accessing' }
BrotliDistanceAlphabet >> widths [
	"The number of more bits of each symbol from symbol 16 on."

	^ widths
]
