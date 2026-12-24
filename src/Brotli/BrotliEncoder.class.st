"
I write Brotli (RFC 7932) to a `BrotliBitWriter`.

	encoder := BrotliEncoder new.
	encoder nextPutAll: 'one ' asByteArray; nextPutAll: 'two' asByteArray; finish.
	Brotli decompress: encoder contents.

`Brotli class>>compress:` is shorter for bytes that are all there, and `BrotliWriteStream` for a stream.

I collect the bytes until there are enough for a meta-block. Then a `BrotliMatcher` finds what was there before, and a `BrotliMetaBlockWriter` writes the result. When that is not smaller than the bytes, I write the bytes as they are.

The level says how much time that may take:
1. One look for each place, and one prefix code for each kind of symbols. For data that is sent once, and quickly.
2. The best of some places.
3. The best of more places and of the words of the built-in dictionary. The data is cut into blocks, and the bytes before a literal choose its code. This is the level if nobody asks for another one.
4. The cheapest of all ways. For files that are written once and read often.

With `dictionary:` I can copy from bytes that the reader knows already. With `allowsLargeWindow:` a copy can reach back a gigabyte, but most readers refuse such data.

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
		'isStarted',
		'level',
		'dictionary',
		'allowsLargeWindow',
		'isFinished'
	],
	#category : 'Brotli-Writing',
	#package : 'Brotli',
	#tag : 'Writing'
}

{ #category : 'accessing' }
BrotliEncoder class >> defaultLevel [

	^ 3
]

{ #category : 'accessing' }
BrotliEncoder class >> largestPrefix [
	"With more bytes of a dictionary before the data, a distance could be too large for the format."

	^ 1 bitShift: 25
]

{ #category : 'accessing' }
BrotliEncoder >> allowsLargeWindow: aBoolean [
	"Allow windows of more than 2^24 bytes. This is an extension of the format (RFC 9841), and most readers refuse such data."

	allowsLargeWindow := aBoolean
]

{ #category : 'accessing' }
BrotliEncoder >> blockSize: anInteger [

	blockSize := anInteger
]

{ #category : 'private' }
BrotliEncoder >> checkNotFinished [

	isFinished ifTrue: [ self error: 'Nothing can be written after the end of the data' ]
]

{ #category : 'accessing' }
BrotliEncoder >> contents [
	"What I wrote. It is complete after `finish`."

	^ output contents
]

{ #category : 'accessing' }
BrotliEncoder >> dictionary: aBrotliDictionary [
	"Copy from its bytes, and use its words. The reader needs the same dictionary. Choose it before the first byte. Of a very large one, I use only the last bytes."

	dictionary := aBrotliDictionary.
	buffer := aBrotliDictionary prefix last: (aBrotliDictionary prefix size min: self class largestPrefix).
	first := end := buffer size.
	metaBlockWriter origin: first
]

{ #category : 'writing' }
BrotliEncoder >> finish [
	"Write the end, once. Nothing can come after it."

	isFinished ifTrue: [ ^ self ].
	isFinished := true.
	end > first
		ifTrue: [ self writeMetaBlock: true ]
		ifFalse: [
				self writeWindow.
				self writeLastMetaBlock ].
	output fillByte
]

{ #category : 'writing' }
BrotliEncoder >> flush [
	"Write all bytes that I have, so that a reader can give them already. This costs a few bytes each time. After the end, there is nothing to write."

	isFinished ifTrue: [ ^ self ].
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
	metaBlockWriter := BrotliMetaBlockWriter on: output.
	buffer := ByteArray new: 4096.
	first := end := 0.
	isStarted := isFinished := allowsLargeWindow := false.
	self
		level: self class defaultLevel;
		windowWidth: 22
]

{ #category : 'accessing' }
BrotliEncoder >> level: anInteger [
	"From 1, the fastest, to 4, the smallest. See the comment of the class. Choose it before the first byte."

	(anInteger between: 1 and: 4) ifFalse: [ self error: 'A level is from 1 to 4' ].
	level := anInteger.
	blockSize := 1 bitShift: (#( 18 18 19 19 ) at: level).
	metaBlockWriter
		isSimple: level < 3;
		isThorough: level = 4
]

{ #category : 'private' }
BrotliEncoder >> makeRoomFor: count [
	"Forget bytes that no copy can reach any more, but only when they are many. Else take a larger buffer."

	| period forgotten larger |
	period := self matcher period.
	forgotten := first - window // period * period.
	forgotten >= (1 bitShift: 20) ifTrue: [
			buffer
				replaceFrom: 1
				to: end - forgotten
				with: buffer
				startingAt: forgotten + 1.
			first := first - forgotten.
			end := end - forgotten.
			matcher moveBy: forgotten.
			metaBlockWriter origin: 0.
			end + count <= buffer size ifTrue: [ ^ self ] ].
	larger := ByteArray new: (buffer size * 2 max: end + count).
	larger
		replaceFrom: 1
		to: end
		with: buffer
		startingAt: 1.
	buffer := larger
]

{ #category : 'accessing' }
BrotliEncoder >> matcher [

	matcher ifNil: [ self matcher: (BrotliMatcher ofLevel: level) ].
	^ matcher
]

{ #category : 'accessing' }
BrotliEncoder >> matcher: aMatcher [

	matcher := aMatcher window: window.
	dictionary ifNotNil: [ matcher dictionary: dictionary prefixSize: first ]
]

{ #category : 'accessing' }
BrotliEncoder >> metaBlockWriter [

	^ metaBlockWriter
]

{ #category : 'writing' }
BrotliEncoder >> next: count putAll: aByteArray startingAt: index [

	| next left |
	self checkNotFinished.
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

	self checkNotFinished.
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
	"A copy can reach back `(1 bitShift: anInteger) - 16` bytes. From 10 to 24, or to 30 with a large window. Choose it before the first byte."

	| largest |
	largest := allowsLargeWindow
		           ifTrue: [ 30 ]
		           ifFalse: [ 24 ].
	(anInteger between: 10 and: largest) ifFalse: [ self error: ('The width of a window is from 10 to {1}' format: { largest }) ].
	windowWidth := anInteger.
	window := (1 bitShift: anInteger) - 16.
	metaBlockWriter isLargeWindow: anInteger > 24
]

{ #category : 'writing' }
BrotliEncoder >> writeAll: aByteArray [
	"All the data at once, with the smallest window for it. The bytes are not copied, except if there is a dictionary. A window smaller than 2^16 bytes would make the header longer."

	self checkNotFinished.
	self windowWidth: (((aByteArray size + 15) highBit max: 16) min: windowWidth).
	end > 0 ifTrue: [
			self nextPutAll: aByteArray.
			^ self finish ].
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

	| mark commands |
	self writeWindow.
	mark := output mark.
	self matcher
		buffer: buffer;
		findFrom: first to: end.
	commands := self matcher commands.
	metaBlockWriter
		write: commands
		of: buffer
		from: first
		to: end
		isLast: isLast.
	(output widthSince: mark) > ((end - first) * 8 + 24) ifTrue: [
			output goBackTo: mark.
			commands forgetCommands.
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
	"The header, once (RFC 7932, section 9.1). The one of a large window is in RFC 9841."

	isStarted ifTrue: [ ^ self ].
	isStarted := true.
	windowWidth = 16 ifTrue: [ ^ output write: 0 width: 1 ].
	windowWidth = 17 ifTrue: [ ^ output write: 1 width: 7 ].
	windowWidth > 24 ifTrue: [
			^ output
				  write: 16r11 width: 8;
				  write: windowWidth width: 6 ].
	windowWidth > 17
		ifTrue: [ output write: (windowWidth - 17) * 2 + 1 width: 4 ]
		ifFalse: [ output write: (windowWidth - 8) * 16 + 1 width: 7 ]
]
