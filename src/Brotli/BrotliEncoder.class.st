"
I write Brotli (RFC 7932) to a `BrotliBitWriter`.

	encoder := BrotliEncoder new.
	encoder nextPutAll: 'one ' asByteArray; nextPutAll: 'two' asByteArray; finish.
	Brotli decompress: encoder contents.

`Brotli class>>compress:` is shorter for bytes that are all there, and `BrotliWriteStream` for a stream.

I collect the bytes until there are enough for a meta-block. Then a `BrotliMatcher` finds what was there before, and a `BrotliMetaBlockWriter` writes the result. When that is not smaller than the bytes, I write the bytes as they are.

- `buffer`, `first`, `end`: the bytes between the places `first` and `end` are not written yet. Before them are those that a copy can reach. Places begin at 0.
- `window`: how far back a copy can reach. `windowWidth` is the number for it in the header.
"
Class {
	#name : 'BrotliEncoder',
	#superclass : 'Object',
	#instVars : [
		'output',
		'matcher',
		'metaBlockWriter',
		'buffer',
		'first',
		'end',
		'windowWidth',
		'window',
		'blockSize',
		'isStarted'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'accessing' }
BrotliEncoder >> contents [
	"What I wrote. It is complete after `finish`."

	^ output contents
]

{ #category : 'writing' }
BrotliEncoder >> finish [
	"Write the end. Nothing can come after it."

	end > first
		ifTrue: [ self writeMetaBlock: true ]
		ifFalse: [
				self writeWindow.
				self writeLastMetaBlock ].
	output fillByte
]

{ #category : 'writing' }
BrotliEncoder >> flush [
	"Write all bytes that I have, so that a reader can give them already. This costs a few bytes each time."

	end > first ifTrue: [ self writeMetaBlock: false ].
	self writeWindow.
	"An empty meta-block with metadata ends at a whole byte."
	output isAtWholeByte ifFalse: [
			output
				write: 6 width: 6;
				fillByte ]
]

{ #category : 'initialization' }
BrotliEncoder >> initialize [

	super initialize.
	output := BrotliBitWriter new.
	matcher := BrotliFastMatcher new.
	metaBlockWriter := BrotliMetaBlockWriter on: output.
	buffer := ByteArray new: 4096.
	first := end := 0.
	blockSize := 1 bitShift: 18.
	isStarted := false.
	self windowWidth: 22
]

{ #category : 'private' }
BrotliEncoder >> makeRoomFor: count [
	"Forget bytes that no copy can reach any more, but only when they are many. Else take a larger buffer."

	| larger |
	first > (window * 2 max: window + (1 bitShift: 20)) ifTrue: [
			| forgotten |
			forgotten := first - window.
			buffer
				replaceFrom: 1
				to: end - forgotten
				with: buffer
				startingAt: forgotten + 1.
			first := first - forgotten.
			end := end - forgotten.
			matcher moveBy: forgotten.
			end + count <= buffer size ifTrue: [ ^ self ] ].
	larger := ByteArray new: (buffer size * 2 max: end + count).
	larger
		replaceFrom: 1
		to: end
		with: buffer
		startingAt: 1.
	buffer := larger
]

{ #category : 'writing' }
BrotliEncoder >> next: count putAll: aByteArray startingAt: index [

	| next left |
	next := index.
	left := count.
	[ left > 0 ] whileTrue: [
			| size |
			size := left min: first + blockSize - end.
			end + size > buffer size ifTrue: [ self makeRoomFor: size ].
			buffer
				replaceFrom: end + 1
				to: end + size
				with: aByteArray
				startingAt: next.
			end := end + size.
			next := next + size.
			left := left - size.
			end - first = blockSize ifTrue: [ self writeMetaBlock: false ] ]
]

{ #category : 'writing' }
BrotliEncoder >> nextPut: aByte [

	end = buffer size ifTrue: [ self makeRoomFor: 1 ].
	end := end + 1.
	buffer at: end put: aByte.
	end - first = blockSize ifTrue: [ self writeMetaBlock: false ]
]

{ #category : 'writing' }
BrotliEncoder >> nextPutAll: aByteArray [

	self next: aByteArray size putAll: aByteArray startingAt: 1
]

{ #category : 'accessing' }
BrotliEncoder >> output [

	^ output
]

{ #category : 'accessing' }
BrotliEncoder >> windowWidth: anInteger [
	"A copy can reach back `(1 bitShift: anInteger) - 16` bytes. From 10 to 24."

	(anInteger between: 10 and: 24) ifFalse: [ self error: 'The width of a window is from 10 to 24' ].
	windowWidth := anInteger.
	window := (1 bitShift: anInteger) - 16.
	matcher window: window
]

{ #category : 'writing' }
BrotliEncoder >> writeAll: aByteArray [
	"All the data at once, with the smallest window for it. The bytes are not copied. A window smaller than 2^16 bytes would make the header longer."

	self windowWidth: (((aByteArray size + 15) highBit max: 16) min: windowWidth).
	buffer := aByteArray.
	[ buffer size - first > blockSize ] whileTrue: [
			end := first + blockSize.
			self writeMetaBlock: false ].
	end := buffer size.
	self finish
]

{ #category : 'private' }
BrotliEncoder >> writeLastMetaBlock [
	"An empty one."

	output write: 3 width: 2
]

{ #category : 'private' }
BrotliEncoder >> writeMetaBlock: isLast [

	| mark |
	self writeWindow.
	mark := output mark.
	matcher
		buffer: buffer;
		findFrom: first to: end.
	metaBlockWriter
		write: matcher commands
		of: buffer
		from: first
		to: end
		isLast: isLast.
	(output widthSince: mark) > (end - first * 8 + 24) ifTrue: [
			output goBackTo: mark.
			matcher commands forgetCommands.
			self writeStoredMetaBlock.
			isLast ifTrue: [ self writeLastMetaBlock ] ].
	first := end
]

{ #category : 'private' }
BrotliEncoder >> writeStoredMetaBlock [
	"The bytes as they are."

	metaBlockWriter writeStored: buffer from: first to: end
]

{ #category : 'private' }
BrotliEncoder >> writeWindow [
	"The header, once (RFC 7932, section 9.1)."

	isStarted ifTrue: [ ^ self ].
	isStarted := true.
	windowWidth = 16 ifTrue: [ ^ output write: 0 width: 1 ].
	windowWidth = 17 ifTrue: [ ^ output write: 1 width: 7 ].
	windowWidth > 17
		ifTrue: [ output write: windowWidth - 17 * 2 + 1 width: 4 ]
		ifFalse: [ output write: windowWidth - 8 * 16 + 1 width: 7 ]
]
