import HyperswitchAuthentication

@objc(HyperswitchAuthModule)
class HyperswitchAuthModule: NSObject {
  private var authSession: AuthenticationSession?
  private var authConfiguration: AuthenticationConfiguration?
  private var transaction: Transaction?
  private var challengeParameters: ChallengeParameters?
  private let vc = RCTPresentedViewController()
  private let challengeStatusReceiver = HyperswitchChallengeManager()
  
  @objc
  func initializeThreeDS(
    _ configuration: NSDictionary,
    _ hsSDKEnvironment: NSString,
    _ callback: @escaping RCTResponseSenderBlock) {
      var initStatus: [String:Any] = [:];
      
      self.authSession = AuthenticationSession(
        publishableKey: "pk_snd_test"
      )
      
      self.authConfiguration = AuthenticationConfiguration(
        apiKey: configuration["jwtToken"] as? String,
        preferredProvider: .cardinal
      )
      
      do {
        try authSession?.initThreeDsSession(authIntentClientSecret: "authIntentClientSecret", configuration: self.authConfiguration!)
        {
          result in
          switch result {
          case .success(let payload):
            initStatus["status"] = "success"
            initStatus["message"] = "sdk initialization successful with payload: \(payload)"
            callback([initStatus])
            return
          case .failure(let error):
            initStatus["status"] = "failure";
            initStatus["message"] = "sdk initialization failed: \(error)";
            callback([initStatus]);
            return
          }
        }
      } catch {
        initStatus["status"] = "failure";
        initStatus["message"] = "sdk initialization failed: \(error)";
        callback([initStatus]);
        return
      }
    }
  
  @objc
  func generateAReqParams(
    _ messageVersion: String,
    _ directoryServerId: String?,
    _ cardBrand: String?,
    _ callback: @escaping RCTResponseSenderBlock
  ) {
    var response: [String: Any] = [:];
    
    do {
      let _transaction = try authSession?.createTransaction(messageVersion: messageVersion, directoryServerId: directoryServerId, cardNetwork: cardBrand)
      self.transaction = _transaction
      
      let _aReqParams = try _transaction?.getAuthenticationRequestParameters()
      
      var authReqMap: [String: String] = [:]
      authReqMap["deviceData"] = _aReqParams?.deviceData ?? ""
      authReqMap["messageVersion"] = _aReqParams?.messageVersion ?? ""
      authReqMap["sdkTransId"] = _aReqParams?.sdkTransactionID ?? ""
      authReqMap["sdkAppId"] = _aReqParams?.sdkAppID ?? ""
      authReqMap["sdkEphemeralKey"] = _aReqParams?.sdkEphemeralPublicKey ?? ""
      authReqMap["sdkReferenceNo"] = _aReqParams?.sdkReferenceNumber ?? ""
      authReqMap["sdkEncryptedData"] = _aReqParams?.sdkEncryptedData ?? ""
      
      response["status"] = "success"
      response["message"] = "AReq Params generation successful"
      callback([response, authReqMap])
    } catch {
      response["status"] = "error"
      response["message"] = "AReq Params generation failure. Error: \(error)"
      callback([response])
    }
  }
  
  @objc
  func recieveChallengeParamsFromRN(
    _ acsSignedContent: String,
    _ acsRefNumber: String,
    _ acsTransactionId: String,
    _ threeDSRequestorAppURL: String?,
    _ threeDSServerTransId: String,
    _ callback: @escaping RCTResponseSenderBlock
  ) {
    let _challengeParameters = ChallengeParameters(
      threeDSServerTransactionID: threeDSServerTransId,
      acsTransactionID: acsTransactionId,
      acsRefNumber: acsRefNumber,
      acsSignedContent: acsSignedContent,
      threeDSRequestorAppURL: threeDSRequestorAppURL
    )
    self.challengeParameters = _challengeParameters
    
    var response: [String: Any] = [:]
    response["status"] = "success"
    response["message"] = "challenge params receive successful"
    callback([response])
  }
  
  @objc
  func generateChallenge(
    _ callback: @escaping RCTResponseSenderBlock
  ) {
    DispatchQueue.global().async {
      do {
        guard let challengeParams = self.challengeParameters,
              let transaction = self.transaction,
              let vc = self.vc
        else {
          var map: [String: String] = [:]
          map["status"] = "error"
          map["message"] = "doChallenge call unsuccessful"
          callback([map])
          return
        }
        
        try transaction.doChallenge(
          viewController: vc,
          challengeParameters: challengeParams,
          challengeStatusReceiver: self.challengeStatusReceiver,
          timeOut: 5
        )
      } catch let err as NSError {
        var map: [String: String] = [:]
        map["status"] = "error"
        map["message"] = err.localizedDescription
        callback([map])
      }
    }
  }
}
