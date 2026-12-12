# PNG mínimo com o cabeçalho de verdade: é dele que o sistema tira o tamanho do logo.
module PngHelper
  def png(width: 200, height: 100)
    header = "IHDR".b + [ width, height, 8, 6, 0, 0, 0 ].pack("NNC5")
    "\x89PNG\r\n\x1A\n\0\0\0\r".b + header + [ Zlib.crc32(header) ].pack("N")
  end
end

RSpec.configure { |config| config.include PngHelper }
