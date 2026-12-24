Class {
	#name : 'BrotliDistanceAlphabetTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Reading',
	#package : 'Brotli-Tests',
	#tag : 'Reading'
}

{ #category : 'tests' }
BrotliDistanceAlphabetTest >> testDirectDistances [

	| alphabet |
	alphabet := BrotliDistanceAlphabet postfixWidth: 1 directCount: 4 isLarge: false.
	self assert: alphabet size equals: 16 + 4 + 96.
	self assert: (alphabet bases first: 8) equals: #( 1 2 3 4 5 6 9 10 ).
	self assert: (alphabet widths first: 8) equals: #( 0 0 0 0 1 1 1 1 )
]

{ #category : 'tests' }
BrotliDistanceAlphabetTest >> testLargeWindow [
	"The format has more symbols than a reader accepts."

	| alphabet |
	alphabet := BrotliDistanceAlphabet postfixWidth: 0 directCount: 0 isLarge: true.
	self assert: alphabet size equals: 140.
	self assert: alphabet limit equals: 16 + 58.
	self assert: alphabet bases last + (1 << alphabet widths last) - 1 equals: BrotliDistanceAlphabet maximumDistance
]

{ #category : 'tests' }
BrotliDistanceAlphabetTest >> testLargestDistance [
	"RFC 7932, section 4: with no direct codes and no postfix, the largest distance is 2^26 - 4."

	| alphabet |
	alphabet := BrotliDistanceAlphabet postfixWidth: 0 directCount: 0 isLarge: false.
	self assert: alphabet limit equals: 64.
	self assert: alphabet bases last + (1 << alphabet widths last) - 1 equals: 1 << 26 - 4
]

{ #category : 'tests' }
BrotliDistanceAlphabetTest >> testRangesFollowEachOther [

	0 to: 3 do: [ :postfixWidth |
			| alphabet step next |
			alphabet := BrotliDistanceAlphabet postfixWidth: postfixWidth directCount: 15 << postfixWidth isLarge: false.
			self assert: alphabet limit equals: alphabet size.
			step := 1 << postfixWidth.
			next := 15 << postfixWidth + 1.
			15 << postfixWidth + 1 to: alphabet bases size by: step do: [ :index |
					self assert: (alphabet bases at: index) equals: next.
					next := next + (step << (alphabet widths at: index)) ] ]
]
