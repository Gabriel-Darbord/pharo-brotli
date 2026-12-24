Class {
	#name : 'BrotliHistogramTest',
	#superclass : 'TestCase',
	#category : 'Brotli-Tests-Writing',
	#package : 'Brotli-Tests',
	#tag : 'Writing'
}

{ #category : 'private' }
BrotliHistogramTest >> histogramOf: aString [

	^ (BrotliHistogram ofSize: 256)
		  addAll: aString asByteArray from: 1 to: aString size;
		  yourself
]

{ #category : 'tests' }
BrotliHistogramTest >> testCounts [

	| histogram |
	histogram := self histogramOf: 'abca'.
	histogram add: 97.
	histogram addHistogram: (self histogramOf: 'bd').
	self assert: (histogram counts copyFrom: 98 to: 101) equals: #( 3 2 1 1 ).
	self assert: histogram total equals: 7.
	self assert: (histogram symbols first: histogram symbolCount) equals: #( 97 98 99 100 ).
	self deny: histogram isEmpty.
	self assertEmpty: (BrotliHistogram ofSize: 3)
]

{ #category : 'tests' }
BrotliHistogramTest >> testGain [
	"One code for two histograms saves its description, but costs bits when they are different."

	| one same other gain both |
	one := self histogramOf: (String new: 1000 withAll: $a) , (String new: 1000 withAll: $b).
	same := self histogramOf: (String new: 1000 withAll: $a) , (String new: 1000 withAll: $b).
	other := self histogramOf: (String new: 1000 withAll: $c) , (String new: 1000 withAll: $d).
	self assert: (one gainWith: same) > 0.
	self assert: (one gainWith: other) < 0.
	gain := one gainWith: other.
	self assert: (other gainWith: one) equals: gain.
	both := self histogramOf: ''.
	both
		addHistogram: one;
		addHistogram: other.
	"The two codes have no symbol together, so only the constant part of a description is saved."
	self assert: (one width + other width - both width - gain) abs < (BrotliHistogram descriptionWidth * 4).
	self assert: (one gainWith: (BrotliHistogram ofSize: 256)) equals: 0
]

{ #category : 'tests' }
BrotliHistogramTest >> testWidth [

	| unit |
	unit := BrotliHistogram unit.
	self assert: (self histogramOf: 'aaaabbbb') width equals: 8 * unit.
	self assert: (self histogramOf: 'aabc') width equals: 6 * unit.
	self assert: (self histogramOf: 'aaaa') width equals: 0.
	self assert: (BrotliHistogram ofSize: 3) width equals: 0
]

{ #category : 'tests' }
BrotliHistogramTest >> testWidthOfManySymbols [
	"There is no exact number in the table for large counts."

	| histogram exact |
	histogram := BrotliHistogram ofSize: 3.
	histogram addAll: (ByteArray new: 100000 withAll: 1) from: 1 to: 100000.
	histogram addAll: (ByteArray new: 5000 withAll: 2) from: 1 to: 5000.
	exact := 105000 * (105000 log: 2) - (100000 * (100000 log: 2)) - (5000 * (5000 log: 2)).
	self assert: (histogram width / BrotliHistogram unit - exact) abs < (exact / 1000)
]
