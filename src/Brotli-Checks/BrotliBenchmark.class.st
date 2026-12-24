"
I measure sizes and times of a file, beside gzip in Pharo.

	BrotliBenchmark tableFor: 'page.html' asFileReference

Each number is the best of three runs. Nothing else should run at the same time.
"
Class {
	#name : 'BrotliBenchmark',
	#superclass : 'Object',
	#instVars : [
		'bytes'
	],
	#category : 'Brotli-Checks',
	#package : 'Brotli-Checks'
}

{ #category : 'measuring' }
BrotliBenchmark class >> tableFor: aFileReference [

	^ (self new
		   setBytes: (aFileReference binaryReadStreamDo: [ :stream | stream upToEnd ]);
		   yourself) table
]

{ #category : 'measuring' }
BrotliBenchmark class >> writeSizesOf: originalsName to: sizesName [
	"One line for each record: the size with gzip in Pharo, and with each level. `checks/sizes.py` makes a table of them."

	sizesName asFileReference writeStreamDo: [ :sizes |
			originalsName asFileReference binaryReadStreamDo: [ :originals |
					[ originals atEnd ] whileFalse: [
							| benchmark |
							benchmark := self new
								             setBytes: (originals next: ((originals next: 4) unsignedLongAt: 1 bigEndian: false));
								             yourself.
							sizes
								<< (benchmark sizes joinUsing: ' ');
								lf ] ] ]
]

{ #category : 'private' }
BrotliBenchmark >> gzip [

	^ ByteArray streamContents: [ :stream |
			  | gzip |
			  gzip := GZipWriteStream on: stream.
			  gzip
				  nextPutAll: bytes;
				  close ]
]

{ #category : 'initialization' }
BrotliBenchmark >> setBytes: aByteArray [

	bytes := aByteArray
]

{ #category : 'measuring' }
BrotliBenchmark >> sizes [

	^ { self gzip size } , ((1 to: 4) collect: [ :level | (Brotli compress: bytes level: level) size ])
]

{ #category : 'measuring' }
BrotliBenchmark >> table [
	"A table in Markdown."

	^ String streamContents: [ :stream |
			  stream
				  << '| Writer | Bytes | Write, ms | Read, ms |';
				  lf;
				  << '| --- | ---: | ---: | ---: |';
				  lf.
			  self
				  writeRow: 'gzip in Pharo'
				  packing: [ self gzip ]
				  unpacking: [ :packed | (GZipReadStream on: packed) upToEnd ]
				  on: stream.
			  1 to: 4 do: [ :level |
					  self
						  writeRow: 'Brotli, level ' , level asString
						  packing: [ Brotli compress: bytes level: level ]
						  unpacking: [ :packed | Brotli decompress: packed ]
						  on: stream ] ]
]

{ #category : 'private' }
BrotliBenchmark >> timeToRun: aBlock [

	^ (1 to: 3) inject: SmallInteger maxVal into: [ :best :each |
			  Smalltalk garbageCollect.
			  best min: aBlock millisecondsToRun ]
]

{ #category : 'private' }
BrotliBenchmark >> writeRow: aString packing: packBlock unpacking: unpackBlock on: aStream [

	| packed writeTime readTime |
	writeTime := self timeToRun: [ packed := packBlock value ].
	readTime := self timeToRun: [ (unpackBlock value: packed) size = bytes size ifFalse: [ self error: 'The size is wrong' ] ].
	aStream
		<< ('| {1} | {2} | {3} | {4} |' format: {
						 aString.
						 packed size.
						 writeTime.
						 readTime });
		lf
]
