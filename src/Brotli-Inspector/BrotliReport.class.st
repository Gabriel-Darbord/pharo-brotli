"
I tell what is in a Brotli file: its blocks, and where its bytes go.

	(BrotliReport onBytes: (Brotli compress: 'A long page' utf8Encoded)) shares

`onFile:` reads a file.

Inspect me, or a file whose name ends with `.br`, to see this in tables.

When the data is wrong, I have the blocks before the wrong place, and `error` says what is wrong. I stop after 256 MB of output.

- `blocks`: a `BrotliBlockReport` for each meta-block.
- `windowSize`: how far back a copy can go, in bytes.
- `packedSize`: the size of the file. `size`: the size of the original.
"
Class {
	#name : 'BrotliReport',
	#superclass : 'Object',
	#instVars : [
		'blocks',
		'windowSize',
		'packedSize',
		'error'
	],
	#category : 'Brotli-Inspector',
	#package : 'Brotli-Inspector'
}

{ #category : 'inspecting' }
BrotliReport class >> columns [
	"Titles of the table of blocks, and what is in the column. Sizes are in bytes."

	^ {
		  ('Kind' -> [ :block | block kind ]).
		  ('At' -> [ :block | block firstBit // 8 ]).
		  ('Packed' -> [ :block | (block width / 8) rounded ]).
		  ('Original' -> [ :block | block size ]).
		  ('Codes' -> [ :block | (block codesWidth / 8) rounded ]).
		  ('Literals' -> [ :block | block literalCount ]).
		  ('Copies' -> [ :block | block copyCount ]).
		  ('Words' -> [ :block | block wordCount ]).
		  ('Literal types' -> [ :block | block literalBlocks ]).
		  ('Command types' -> [ :block | block commandBlocks ]).
		  ('Distance types' -> [ :block | block distanceBlocks ]).
		  ('Literal codes' -> [ :block | block literalCodes ]).
		  ('Distance codes' -> [ :block | block distanceCodes ]) }
]

{ #category : 'instance creation' }
BrotliReport class >> onBytes: aByteArray [

	^ self new
		  read: aByteArray;
		  yourself
]

{ #category : 'instance creation' }
BrotliReport class >> onFile: aFileReference [

	^ self onBytes: (aFileReference binaryReadStreamDo: [ :stream | stream upToEnd ])
]

{ #category : 'accessing' }
BrotliReport >> blocks [

	^ blocks
]

{ #category : 'accessing' }
BrotliReport >> error [
	"What is wrong with the data, or nil."

	^ error
]

{ #category : 'inspecting' }
BrotliReport >> inspectionBlocks: aBuilder [

	<inspectorPresentationOrder: 1 title: 'Blocks'>
	| table |
	table := aBuilder newTable.
	self class columns do: [ :column |
			table addColumn: (SpStringTableColumn new
					 title: column key;
					 evaluated: column value;
					 beSortable;
					 yourself) ].
	^ table
		  beResizable;
		  items: blocks;
		  yourself
]

{ #category : 'inspecting' }
BrotliReport >> inspectionShares: aBuilder [

	<inspectorPresentationOrder: 0 title: 'Bytes'>
	^ aBuilder newPresenter
		  layout: (SpBoxLayout newTopToBottom
				   spacing: 4;
				   add: (aBuilder newLabel label: self summary) expand: false;
				   add:
					   (self tableOf: (self shares collect: [ :pair | pair key -> (pair value / 8) ]) titled: 'Where the bytes go' in: aBuilder);
				   add: (self tableOf: self sources titled: 'Where the original comes from' in: aBuilder);
				   yourself);
		  yourself
]

{ #category : 'accessing' }
BrotliReport >> packedSize [

	^ packedSize
]

{ #category : 'printing' }
BrotliReport >> printOn: aStream [

	super printOn: aStream.
	aStream << '(' << self summary << ')'
]

{ #category : 'initialization' }
BrotliReport >> read: aByteArray [

	| analyzer |
	packedSize := aByteArray size.
	analyzer := BrotliAnalyzer onBytes: aByteArray.
	analyzer maximumSize: 1 << 28.
	[ analyzer analyze ]
		on: BrotliError
		do: [ :signal | error := signal description ].
	blocks := analyzer blocks.
	windowSize := analyzer windowSize ifNil: [ 0 ]
]

{ #category : 'accessing' }
BrotliReport >> shares [
	"Associations from each kind of content to its number of bits. The bits that fill the last byte belong to the headers. After an error, some of the file was not read."

	| shares rest |
	shares := {
		          ('Literals' -> #literalsWidth).
		          ('Commands' -> #commandsWidth).
		          ('Distances' -> #distancesWidth).
		          ('Codes and context maps' -> #codesWidth).
		          ('Bytes that are not compressed' -> #bytesWidth) } collect: [ :pair |
		          pair key -> (blocks sumNumbers: [ :block | block perform: pair value ]) ].
	rest := packedSize * 8 - (shares sumNumbers: [ :pair | pair value ]).
	error ifNil: [ ^ shares copyWith: 'Headers' -> rest ].
	^ shares copyWith: 'Headers and what was not read' -> rest
]

{ #category : 'accessing' }
BrotliReport >> size [

	^ blocks sumNumbers: [ :block | block size ]
]

{ #category : 'accessing' }
BrotliReport >> sources [
	"Associations from each source of the original bytes to its number of bytes."

	^ {
		  ('Literals' -> (blocks sumNumbers: [ :block | block literalCount ])).
		  ('Copies' -> (blocks sumNumbers: [ :block | block copiedSize ])).
		  ('Words of the dictionary' -> (blocks sumNumbers: [ :block | block wordsSize ])).
		  ('Bytes that are not compressed' -> (blocks sumNumbers: [ :block | block storedSize ])) }
]

{ #category : 'printing' }
BrotliReport >> summary [

	^ String streamContents: [ :stream |
			  stream
				  print: packedSize;
				  << ' bytes give ';
				  print: self size;
				  << ', with a window of ';
				  print: windowSize;
				  << ' and ';
				  print: blocks size;
				  << (blocks size = 1
						   ifTrue: [ ' block' ]
						   ifFalse: [ ' blocks' ]).
			  error ifNotNil: [ stream << '. Wrong data: ' << error ] ]
]

{ #category : 'inspecting' }
BrotliReport >> tableOf: pairs titled: aString in: aBuilder [

	| total |
	total := (pairs sumNumbers: [ :pair | pair value ]) max: 1.
	^ aBuilder newTable
		  addColumn: (SpStringTableColumn title: aString evaluated: [ :pair | pair key ]);
		  addColumn: ((SpStringTableColumn title: 'Bytes' evaluated: [ :pair | pair value rounded ])
				   width: 100;
				   yourself);
		  addColumn:
			  ((SpStringTableColumn title: '%' evaluated: [ :pair | (pair value * 100 / total) asFloat printShowingDecimalPlaces: 1 ])
				   width: 60;
				   yourself);
		  items: pairs;
		  yourself
]

{ #category : 'accessing' }
BrotliReport >> windowSize [

	^ windowSize
]
