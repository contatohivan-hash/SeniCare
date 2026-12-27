import XCTest

@testable import Runner

class RunnerTests: XCTestCase {
  func testIdentificadorEstavel() {
    XCTAssertEqual(
      AlarmeDoIphone.identificador(1_000_000_001), AlarmeDoIphone.identificador(1_000_000_001))
  }

  func testIdentificadoresDiferentes() {
    XCTAssertNotEqual(
      AlarmeDoIphone.identificador(1_000_000_001), AlarmeDoIphone.identificador(1_000_000_002))
  }

  func testAdiamentoFicaAntesDasOcorrencias() {
    XCTAssertLessThan(
      AlarmeDoIphone.identificador(600_000_001).uuidString,
      AlarmeDoIphone.identificador(1_000_000_000).uuidString)
  }
}
