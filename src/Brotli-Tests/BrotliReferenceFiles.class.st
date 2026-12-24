"
I have the small compressed files of the reference implementation, each with its original. The large ones are too much for a repository. The checks in the folder `checks` download and read them all.

They come from https://github.com/google/brotli, version 1.2.1, folder tests/testdata. This is the notice:

Copyright (c) 2009, 2010, 2013-2016 by the Brotli Authors.

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the ""Software""), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED ""AS IS"", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
"
Class {
	#name : 'BrotliReferenceFiles',
	#superclass : 'Object',
	#category : 'Brotli-Tests-Resources',
	#package : 'Brotli-Tests',
	#tag : 'Resources'
}

{ #category : 'accessing' }
BrotliReferenceFiles class >> do: aBlock [
	"Evaluate the block with the compressed bytes and the original of each file."

	self files do: [ :each | aBlock value: each first base64Decoded value: each second asByteArray ].
	self empty do: [ :each | aBlock value: each base64Decoded value: #[  ] ]
]

{ #category : 'private' }
BrotliReferenceFiles class >> empty [
	"Different ways to write nothing: each window size, and metadata."

	^ #( 'Bg==' 'gQE=' 'oQE=' 'sQE=' 'wQE=' '0QE=' '4QE=' '8QE=' 'Mw==' 'NQ==' 'Nw==' 'OQ==' 'Ow==' 'PQ==' 'Pw==' 'Gg==' 'gRYAWA==' )
]

{ #category : 'private' }
BrotliReferenceFiles class >> files [

	| zeros fox ukko |
	zeros := ByteArray new: 262144.
	fox := 'The quick brown fox jumps over the lazy dog'.
	ukko := 'ukko nooa, ukko nooa oli kunnon mies, kun han meni saunaan, pisti laukun naulaan, ukko nooa, ukko nooa oli kunnon mies.'.
	^ {
		  { 'GxMAAKSwsuqBRwKK'. 'XXXXXXXXXXYYYYYYYYYY' }.
		  {
			  'Gz8AACSw4pmAEg=='.
			  (String new: 64 withAll: $X) }.
		  {
			  'CxWAVGhlIHF1aWNrIGJyb3duIGZveCBqdW1wcyBvdmVyIHRoZSBsYXp5IGRvZwM='.
			  fox }.
		  {
			  'W/+vAsAieVz7WoxCO/QlVRlakpmxNcgZnp4Ke0uQuTyYyAlA8+bZTeRtZRsnhxNfpukwlns8FdhTHA=='.
			  (fox repeat: 4096) }.
		  {
			  'G3YAABRKrJt6veGXnX+OwoI2DpzgkAP3i5445rYAq8PKoMLaZjbczYCNLiHXbuPqTLjw0rjHwnBNOvBpfqG4RXOrxFce'.
			  ukko }.
		  { 'CwCAWAM='. 'X' }.
		  { 'AAAQWAM='. 'X' }.
		  { 'LABYAAAIWAM='. 'X' }.
		  { 'AAAQWA0='. 'X' }.
		  { 'oQAAAACBFQgEAA=='. 'X' }.
		  { 'CwKAWHl6enkD'. 'Xyzzy' }.
		  {
			  'W///A2ACIB4LKPd+AA=='.
			  zeros }.
		  {
			  'If3/B/wTAPFYIJB7H6D//4B/AiAOiwB07wPCDgCEIlS6OqeywY9LHzF4aZcc9sAGnIAm2gA02AZX4pKBgWWl25DNhX7wFDqShVP7LnSEl8LZKlxGpBa+un9hmI4gZkZPtyGbhKcQkeXUvg8='.
			  (zeros , ukko asByteArray) } }
]
