/// All user-visible copy lives in this file for consistency and future
/// localisation (Hindi and Marathi).
class AppStrings {
  const AppStrings._();

  static const String appName = 'TrustTag';
  static const String appTagline = 'Digital warranties & product ownership';
  static const String themePreviewTitle = 'Design theme preview';
  static const String toggleThemeLabel = 'Switch light or dark theme';
  static const String retry = 'Retry';
  static const String cancel = 'Cancel';
  static const String copyAction = 'Copy';
  static const String copiedMessage = 'Copied to clipboard.';
  static const String clearChatAction = 'Clear chat';
  static const String resendOtpAction = 'Resend code';
  static const String otpResentMessage = 'Verification code resent to your mobile.';
  static const String resolveFlagAction = 'Resolve';
  static const String flagResolvedMessage = 'Flag resolved and logged in audit trail.';
  static const String addProductAction = 'Add product';
  static const String addPlanAction = 'Add plan';
  static const String markAllReadAll = 'Mark all read';
  static const String exportJsonTitle = 'Your data export (JSON)';
  static const String copyJsonAction = 'Copy JSON';
  static const String deleteWarrantyAction = 'Remove record';
  static const String warrantyRemovedMessage = 'Uploaded warranty removed from wallet.';
  static const String invoicePreviewTitle = 'Digital purchase invoice';
  static const String pdfCardPreviewTitle = 'Warranty certificate card';
  static const String noFlagsTitle = 'All clear';
  static const String noFlagsBody = 'No flagged activity needs review right now.';
  static const String noNotificationsTitle = 'No notifications';
  static const String noNotificationsBody = 'Updates about warranties and claims appear here.';
  static const String noMatchingWarrantiesTitle = 'No matching warranties';
  static const String noMatchingWarrantiesBody =
      'No warranties match your search or selected filter.';
  static const String clearFiltersAction = 'Clear filters';
  static const String noWarrantiesForAssistantTitle = 'Add a warranty first';
  static const String noWarrantiesForAssistantBody =
      'Once a warranty is in your wallet, you can ask questions about its policy here.';
  static const String noIssuedTitle = 'No warranties issued yet';
  static const String noIssuedBody =
      'Warranties issued at the counter will appear here with verification status.';
  static const String noAuthsTitle = 'No authorisations yet';
  static const String noAuthsBody =
      'Request approval from a manufacturer to start issuing brand-verified warranties.';
  static const String noProductsTitle = 'No products registered';
  static const String noProductsBody =
      'Register a product model and serial format so authorised retailers can issue warranties.';
  static const String noPlansTitle = 'No renewal plans yet';
  static const String noPlansBody =
      'Create an extended coverage plan so customers can renew eligible warranties.';
  static const String noMfgClaimsTitle = 'No claims to review';
  static const String noMfgClaimsBody =
      'Customer warranty claims routed to your brand will appear here with AI explanations.';
  static const String noBusinessesTitle = 'No business accounts';
  static const String noBusinessesBody =
      'New retailer and manufacturer sign-ups will appear here for verification.';
  static const String noAuditLogsTitle = 'No audit events yet';
  static const String noAuditLogsBody =
      'Approvals, warranty issuance, renewals, and privacy actions are logged here.';
  static const String noWorkflowRunsTitle = 'No workflow runs yet';
  static const String noWorkflowRunsBody =
      'Automated issuance traces will appear here after the first warranty attempt.';
  static const String close = 'Close';
  static const String loadingContent = 'Loading content';
  static const String errorIconLabel = 'Error';
  static const String advisoryLabel = 'Advisory';
  static const String advisoryDisclaimer =
      'A person at the manufacturer makes the final decision.';
  static const String mockBannerNotice =
      'Frontend prototype using local sample records';

  // Status labels
  static const String statusActive = 'Active';
  static const String statusExpired = 'Expired';
  static const String statusInReview = 'In review';
  static const String statusDeclined = 'Declined';

  static String statusExpiringInDays(int days) {
    if (days <= 0) return 'Expiring today';
    if (days == 1) return 'Expiring in 1 day';
    return 'Expiring in $days days';
  }

  // Verification levels
  static const String verifyBrand = 'Brand verified';
  static const String verifyRetailer = 'Retailer issued';
  static const String verifyUploaded = 'Uploaded by you';
  static const String verifyBrandExplain =
      'The manufacturer is registered on TrustTag and approved the issuing retailer.';
  static const String verifyRetailerExplain =
      'Issued by a verified retailer. The manufacturer has not yet verified this record directly.';
  static const String verifyUploadedExplain =
      'Added by you from your bill or card. It has not been verified by a brand or retailer.';

  // Auth & Login
  static const String signInTitle = 'Sign in to TrustTag';
  static const String signInSubtitle =
      'Access your digital warranties, issue records, or verify businesses.';
  static const String openThemePreview = 'Theme preview';
  static const String roleSignedOut = 'Signed out';
  static const String roleCustomer = 'Customer';
  static const String roleRetailer = 'Retailer';
  static const String roleManufacturer = 'Manufacturer';
  static const String roleAdmin = 'Admin';
  static const String phoneLabel = 'Mobile number';
  static const String phoneHint = '90000 00001';
  static const String otpLabel = 'Verification code (demo: 123456)';
  static const String sendOtp = 'Send OTP';
  static const String verifyAndContinue = 'Verify and continue';
  static const String emailLabel = 'Work email';
  static const String passwordLabel = 'Password';
  static const String signInAction = 'Sign in';
  static const String signOutAction = 'Sign out';
  static const String demoQuickSignIn = 'Use demo account';
  static const String consentText =
      'I agree to use my mobile number only to identify my account and deliver warranties. Notice v1.0.';
  static const String consentRequired =
      'Please accept the privacy notice to continue.';
  static const String invalidPhone = 'Enter a valid 10-digit Indian mobile number.';
  static const String invalidOtp = 'Enter the 6-digit demo code 123456.';
  static const String invalidEmail = 'Enter a valid work email address.';
  static const String missingPassword = 'Enter your password.';
  static const String signingIn = 'Signing in...';
  static const String liveFirebaseNotice =
      'Connected to live Firebase project trusttag-app';
  static const String authDemoNote =
      'No Aadhaar or government ID is collected. Demo OTP is 123456.';

  // Navigation
  static const String navWallet = 'Wallet';
  static const String navAssistant = 'Assistant';
  static const String navClaims = 'Claims';
  static const String navProfile = 'Profile';
  static const String navIssue = 'Issue';
  static const String navAuthorisations = 'Authorisations';
  static const String navOverview = 'Overview';
  static const String navCatalogue = 'Catalogue';
  static const String navVerification = 'Verification';
  static const String navAudit = 'Audit & flags';
  static const String navWorkflows = 'Workflows';

  // Customer Wallet (DigiLocker-inspired)
  static const String walletGreeting = 'Your warranty wallet';
  static const String walletSubtitle = 'Issued warranties and uploaded bills in one place';
  static const String searchWarrantiesHint = 'Search brand, model, or serial';
  static const String issuedDocumentsHeading = 'Issued warranties';
  static const String categoriesHeading = 'Categories';
  static const String addWarrantyAction = 'Add warranty';
  static const String addWarrantyTitle = 'Add warranty from document';
  static const String addWarrantyNote =
      'Self-added records are labelled "Uploaded by you" until verified by a brand.';
  static const String filterAll = 'All';
  static const String filterActive = 'Active';
  static const String filterExpiring = 'Expiring soon';
  static const String filterExpired = 'Expired';
  static const String labelSerial = 'Serial';
  static const String labelPurchased = 'Purchased';
  static const String labelExpires = 'Expires';
  static const String labelRetailer = 'Issued by';
  static const String labelCategory = 'Category';
  static const String labelWarrantyTerm = 'Coverage term';
  static const String labelWarrantyId = 'Warranty ID';
  static const String labelQrToken = 'QR token';

  // Detail & Renewal
  static const String sectionKeyFacts = 'Warranty summary';
  static const String sectionCoverage = 'Coverage clauses';
  static const String sectionDocuments = 'Documents & verification';
  static const String sectionRenewals = 'Renewal & extension plans';
  static const String sectionHistory = 'History';
  static const String docInvoice = 'Purchase invoice';
  static const String docPdfCard = 'Warranty card PDF';
  static const String docQrVerify = 'Show verification QR';
  static const String qrVerifyHeading = 'Public QR verification';
  static const String qrVerifyPrivacyNote =
      'Only product, brand, status, expiry, and verification level are shared. No phone number or invoice is shown.';
  static const String renewAction = 'Renew plan';
  static const String renewSuccessMessage = 'Warranty extended and receipt added to history.';
  static const String raiseClaimAction = 'Raise a claim';

  // Explainability & Workflows
  static const String howDecidedTitle = 'How this was decided';
  static const String factsUsedHeading = 'Facts used';
  static const String policyClausesHeading = 'Policy clauses';
  static const String reasoningHeading = 'Reasoning';
  static const String workflowTimelineTitle = 'Workflow run trace';

  // AI Assistant
  static const String assistantTitle = 'Policy assistant';
  static const String assistantSubtitle =
      'Grounded answers citing only retrieved warranty clauses';
  static const String selectWarrantyLabel = 'Warranty';
  static const String askPlaceholder = 'Ask about coverage or exclusions';
  static const String askAction = 'Ask';
  static const String suggestedQuestionsLabel = 'Try asking';
  static const String assistantEmptyTitle = 'Ask about your warranty';
  static const String assistantEmptyBody =
      'Answers cite policy clause IDs and refuse when terms do not cover your question.';
  static const String refusedBadge = 'Not in policy';

  // Claims
  static const String claimsTitle = 'Claims';
  static const String claimsEmptyTitle = 'No claims yet';
  static const String claimsEmptyBody =
      'Draft a claim with guided policy checks and confirm before submitting.';
  static const String newClaimTitle = 'Draft a warranty claim';
  static const String issueDescriptionLabel = 'Describe the problem';
  static const String draftClaimAction = 'Check policy & draft';
  static const String confirmSubmitClaim = 'Confirm & submit claim';
  static const String claimReviewNote =
      'AI suggests a category as advisory only. Submitting sends the claim to the manufacturer.';

  // Profile
  static const String profileTitle = 'Profile & privacy';
  static const String notificationsHeading = 'Notifications';
  static const String markAllRead = 'Mark read';
  static const String privacyHeading = 'Privacy controls';
  static const String consentRecordLabel = 'Consent notice v1.0 accepted';
  static const String exportDataAction = 'Export my data';
  static const String deleteDataAction = 'Delete my data';
  static const String deleteConfirmTitle = 'Delete my data?';
  static const String deleteConfirmBody =
      'This removes your personal profile and anonymises linked warranty records in the demo.';
  static const String exportDoneMessage = 'Data export copied for download.';
  static const String deleteDoneMessage = 'Uploaded records, notifications, and chats cleared.';

  // Retailer
  static const String retailerHomeTitle = 'Retailer counter';
  static const String issueWarrantyTitle = 'Issue digital warranty';
  static const String issueWarrantyAction = 'Issue warranty';
  static const String customerPhoneLabel = 'Customer mobile number';
  static const String productLabel = 'Product';
  static const String serialNumberLabel = 'Serial number';
  static const String purchaseDateLabel = 'Purchase date (YYYY-MM-DD)';
  static const String requestAuthAction = 'Request authorisation';
  static const String recentIssuedHeading = 'Recently issued warranties';
  static const String workflowResultHeading = 'Latest workflow result';

  // Manufacturer
  static const String manufacturerHomeTitle = 'Manufacturer console';
  static const String approveAction = 'Approve';
  static const String rejectAction = 'Reject';
  static const String revokeAction = 'Revoke';
  static const String setInReviewAction = 'Mark in review';
  static const String approveClaimAction = 'Approve claim';
  static const String declineClaimAction = 'Decline claim';
  static const String productsHeading = 'Registered products & policies';
  static const String plansHeading = 'Renewal plans';

  // Admin
  static const String adminHomeTitle = 'Admin console';
  static const String verifyBusinessAction = 'Verify';
  static const String suspendAction = 'Suspend';
  static const String flaggedHeading = 'Flagged activity';
  static const String auditLogHeading = 'Audit log';

  // Stub & theme preview strings
  static const String stubRoleExplanation =
      'Role shell placeholder for Phase 0. Business features start in Phase 1.';
  static const String currentRolePrefix = 'Current role: ';
  static const String switchRoleHeading = 'Stub role switcher';
  static const String previewTypographyHeading = 'Typography scale';
  static const String previewColorsHeading = 'Colour tokens';
  static const String previewStatusHeading = 'Status chips';
  static const String previewStatesHeading = 'Shared states';
  static const String previewSampleProduct = 'Aster AW-7 Washing Machine';
  static const String previewSampleSerial = 'AS-123456';
  static const String previewSampleDates =
      'Purchased 01 Nov 2026 • Expires 01 Nov 2028';
  static const String previewSampleCaption =
      'Warranty ID: wt-2026-0001 • Brand verified';
  static const String previewEmptyTitle = 'No warranties yet';
  static const String previewEmptyBody =
      'Warranties issued by an authorised retailer appear here.';
  static const String previewEmptyAction = 'Add warranty';
  static const String previewErrorTitle = 'Could not load warranties';

  // Error code mapping from docs/04-API_CONTRACTS.md
  static String errorForCode(String code) {
    switch (code) {
      case 'unauthenticated':
        return 'Please sign in to continue.';
      case 'permission-denied':
        return 'Your account does not have permission for this action.';
      case 'invalid-argument':
        return 'Please check the entered details and try again.';
      case 'RETAILER_NOT_AUTHORISED':
        return 'Your shop is not approved by this manufacturer for this category.';
      case 'PRODUCT_NOT_FOUND':
        return 'This product could not be found or is inactive.';
      case 'SERIAL_FORMAT_INVALID':
        return 'The serial number does not match the manufacturer format.';
      case 'SERIAL_ALREADY_REGISTERED':
        return 'This serial number is already registered for this brand.';
      case 'PURCHASE_DATE_INVALID':
        return 'The purchase date is invalid or in the future.';
      case 'RENEWAL_NOT_ELIGIBLE':
        return 'This warranty is outside the eligible renewal window.';
      case 'ALREADY_PROCESSED':
        return 'This request was already processed.';
      case 'AI_UNAVAILABLE':
        return 'Assistant is temporarily unavailable. Please contact the authorised service centre.';
      case 'RATE_LIMITED':
        return 'Too many requests. Please wait a moment and try again.';
      default:
        return 'Something went wrong. Please try again.';
    }
  }
}
