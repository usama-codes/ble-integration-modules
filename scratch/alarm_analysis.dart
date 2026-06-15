void main() {
  // Let's test combinations of 10 and 40 that yield 192 (0xC0) and 48 (0x30)
  int h = 10;
  int m = 40;
  
  // Maybe it is:
  // hour + something?
  // Let's look at binary:
  // h = 10  = 00001010
  // m = 40  = 00101000
  // 192     = 11000000
  // 48      = 00110000
  
  // Let's print different representations
  print('192 in binary: ${192.toRadixString(2).padLeft(8, '0')}');
  print('48 in binary: ${48.toRadixString(2).padLeft(8, '0')}');
  
  print('10 in binary: ${10.toRadixString(2).padLeft(8, '0')}');
  print('40 in binary: ${40.toRadixString(2).padLeft(8, '0')}');
}
