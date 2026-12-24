"
I cut the symbols of one kind into blocks, so that each block has data of one sort, with a prefix code that fits it.

I take a piece of the symbols after the other, and give it the type of blocks where it needs the fewest bits, or a new one. At the end I join types that are nearly the same.
"
Class {
	#name : 'BrotliSplitter',
	#superclass : 'Object',
	#instVars : [
		'symbols',
		'size',
		'alphabetSize',
		'pieceSize',
		'histograms',
		'split'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'accessing' }
BrotliSplitter >> pieceSize: anInteger [

	pieceSize := anInteger
]

{ #category : 'accessing' }
BrotliSplitter >> splitOf: anArray size: anInteger alphabetSize: another [

	| type clustering |
	symbols := anArray.
	size := anInteger.
	alphabetSize := another.
	histograms := OrderedCollection new.
	split := BrotliBlockSplit new.
	type := 1.
	1 to: (size // pieceSize max: 1) do: [ :number |
			| histogram first last |
			first := (number - 1) * pieceSize + 1.
			last := size - first + 1 < (pieceSize * 2)
				        ifTrue: [ size ]
				        ifFalse: [ first + pieceSize - 1 ].
			histogram := (BrotliHistogram ofSize: alphabetSize)
				             addAll: symbols from: first to: last;
				             yourself.
			type := self typeFor: histogram after: type.
			split add: last - first + 1 type: type - 1 ].
	histograms size = 1 ifTrue: [ ^ split ].
	clustering := BrotliClustering on: histograms.
	^ split withTypes: clustering numbers
]

{ #category : 'private' }
BrotliSplitter >> typeFor: histogram after: type [
	"Answer the number of the best type. To change the type needs about 30 bits."

	| best bestGain |
	best := nil.
	bestGain := histograms size < 256
		            ifTrue: [ -1920 ]
		            ifFalse: [ SmallInteger minVal ].
	histograms withIndexDo: [ :each :index |
			| gain |
			gain := each gainWith: histogram.
			index = type ifFalse: [ gain := gain - 1920 ].
			gain > bestGain ifTrue: [
					bestGain := gain.
					best := index ] ].
	best ifNotNil: [
			(histograms at: best) addHistogram: histogram.
			^ best ].
	histograms add: histogram.
	^ histograms size
]
