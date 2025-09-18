;; Decentralized Trade Credit System
;; A smart contract for issuing and managing trade credits between businesses

;; Error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u1001))
(define-constant ERR-INVALID-AMOUNT (err u1002))
(define-constant ERR-CREDIT-NOT-FOUND (err u1003))
(define-constant ERR-INSUFFICIENT-BALANCE (err u1004))
(define-constant ERR-CREDIT-EXPIRED (err u1005))
(define-constant ERR-CREDIT-ALREADY-REDEEMED (err u1006))
(define-constant ERR-BUSINESS-NOT-VERIFIED (err u1007))
(define-constant ERR-INVALID-EXPIRY (err u1008))
(define-constant ERR-SELF-CREDIT-PROHIBITED (err u1009))
(define-constant ERR-CREDIT-LIMIT-EXCEEDED (err u1010))
(define-constant ERR-INVALID-PRINCIPAL (err u1011))
(define-constant ERR-INVALID-STRING (err u1012))
(define-constant ERR-INVALID-CREDIT-ID (err u1013))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Maximum credit amount (10,000 STX equivalent)
(define-constant MAX-CREDIT-AMOUNT u10000000000)

;; Default credit validity period (180 days in blocks, ~30 days = 4320 blocks)
(define-constant DEFAULT-CREDIT-VALIDITY u25920)

;; Data variables
(define-data-var next-credit-id uint u1)
(define-data-var total-credits-issued uint u0)
(define-data-var total-credits-redeemed uint u0)

;; Data maps
;; Business verification status
(define-map verified-businesses 
    principal 
    {
        verified: bool,
        verification-date: uint,
        business-name: (string-ascii 100),
        credit-rating: uint
    }
)

;; Trade credit details
(define-map trade-credits 
    uint 
    {
        issuer: principal,
        recipient: principal,
        amount: uint,
        issued-at: uint,
        expires-at: uint,
        redeemed: bool,
        redeemed-at: (optional uint),
        memo: (string-ascii 500)
    }
)

;; Business credit balances
(define-map credit-balances principal uint)

;; Credit limits for businesses
(define-map credit-limits principal uint)

;; Business to business credit relationships
(define-map business-relationships 
    {issuer: principal, recipient: principal}
    {
        total-credits-issued: uint,
        total-credits-redeemed: uint,
        last-transaction: uint,
        trust-score: uint
    }
)

;; Read-only functions
;; Get business verification status
(define-read-only (get-business-verification (business principal))
    (map-get? verified-businesses business)
)

;; Get trade credit details
(define-read-only (get-trade-credit (credit-id uint))
    (map-get? trade-credits credit-id)
)

;; Get business credit balance
(define-read-only (get-credit-balance (business principal))
    (default-to u0 (map-get? credit-balances business))
)

;; Get business credit limit
(define-read-only (get-credit-limit (business principal))
    (default-to u0 (map-get? credit-limits business))
)

;; Get business relationship details
(define-read-only (get-business-relationship (issuer principal) (recipient principal))
    (map-get? business-relationships {issuer: issuer, recipient: recipient})
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    {
        total-credits-issued: (var-get total-credits-issued),
        total-credits-redeemed: (var-get total-credits-redeemed),
        next-credit-id: (var-get next-credit-id)
    }
)

;; Check if credit is valid and not expired
(define-read-only (is-credit-valid (credit-id uint))
    (match (map-get? trade-credits credit-id)
        credit-data 
            (and 
                (not (get redeemed credit-data))
                (>= (get expires-at credit-data) block-height)
            )
        false
    )
)

;; Private functions
;; Check if business is verified
(define-private (is-business-verified (business principal))
    (match (map-get? verified-businesses business)
        verification-data (get verified verification-data)
        false
    )
)

;; Validate business name
(define-private (is-valid-business-name (name (string-ascii 100)))
    (> (len name) u0)
)

;; Validate memo
(define-private (is-valid-memo (memo (string-ascii 500)))
    (>= (len memo) u0)
)

;; Validate credit ID exists
(define-private (credit-exists (credit-id uint))
    (is-some (map-get? trade-credits credit-id))
)

;; Validate principal is not null/empty
(define-private (is-valid-principal (account principal))
    (and 
        (not (is-eq account (as-contract tx-sender)))
        (not (is-eq account 'SP000000000000000000002Q6VF78))
    )
)

;; Update business relationship
(define-private (update-business-relationship (issuer principal) (recipient principal) (amount uint) (is-redemption bool))
    (let
        (
            (current-relationship 
                (default-to 
                    {total-credits-issued: u0, total-credits-redeemed: u0, last-transaction: u0, trust-score: u50}
                    (map-get? business-relationships {issuer: issuer, recipient: recipient})
                )
            )
        )
        (map-set business-relationships 
            {issuer: issuer, recipient: recipient}
            {
                total-credits-issued: (if is-redemption 
                    (get total-credits-issued current-relationship)
                    (+ (get total-credits-issued current-relationship) amount)
                ),
                total-credits-redeemed: (if is-redemption
                    (+ (get total-credits-redeemed current-relationship) amount)
                    (get total-credits-redeemed current-relationship)
                ),
                last-transaction: block-height,
                trust-score: (let ((new-score (+ (get trust-score current-relationship) u1))) 
                    (if (<= new-score u100) new-score u100))
            }
        )
    )
)

;; Public functions
;; Verify a business (only contract owner)
(define-public (verify-business (business principal) (business-name (string-ascii 100)) (initial-credit-limit uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-principal business) ERR-INVALID-PRINCIPAL)
        (asserts! (is-valid-business-name business-name) ERR-INVALID-STRING)
        (asserts! (<= initial-credit-limit MAX-CREDIT-AMOUNT) ERR-INVALID-AMOUNT)
        (asserts! (> initial-credit-limit u0) ERR-INVALID-AMOUNT)
        
        (map-set verified-businesses business
            {
                verified: true,
                verification-date: block-height,
                business-name: business-name,
                credit-rating: u50
            }
        )
        (map-set credit-limits business initial-credit-limit)
        (ok true)
    )
)

;; Set credit limit for a business (only contract owner)
(define-public (set-credit-limit (business principal) (new-limit uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-business-verified business) ERR-BUSINESS-NOT-VERIFIED)
        (asserts! (<= new-limit MAX-CREDIT-AMOUNT) ERR-INVALID-AMOUNT)
        (asserts! (> new-limit u0) ERR-INVALID-AMOUNT)
        
        (map-set credit-limits business new-limit)
        (ok true)
    )
)

;; Issue a trade credit
(define-public (issue-credit (recipient principal) (amount uint) (validity-blocks uint) (memo (string-ascii 500)))
    (let
        (
            (credit-id (var-get next-credit-id))
            (issuer-limit (get-credit-limit tx-sender))
            (issuer-balance (get-credit-balance tx-sender))
            (expiry-block (+ block-height (if (is-eq validity-blocks u0) DEFAULT-CREDIT-VALIDITY validity-blocks)))
        )
        
        ;; Validations
        (asserts! (is-business-verified tx-sender) ERR-BUSINESS-NOT-VERIFIED)
        (asserts! (is-business-verified recipient) ERR-BUSINESS-NOT-VERIFIED)
        (asserts! (not (is-eq tx-sender recipient)) ERR-SELF-CREDIT-PROHIBITED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= amount MAX-CREDIT-AMOUNT) ERR-INVALID-AMOUNT)
        (asserts! (<= (+ issuer-balance amount) issuer-limit) ERR-CREDIT-LIMIT-EXCEEDED)
        (asserts! (> validity-blocks u0) ERR-INVALID-EXPIRY)
        (asserts! (is-valid-memo memo) ERR-INVALID-STRING)
        
        ;; Create the credit
        (map-set trade-credits credit-id
            {
                issuer: tx-sender,
                recipient: recipient,
                amount: amount,
                issued-at: block-height,
                expires-at: expiry-block,
                redeemed: false,
                redeemed-at: none,
                memo: memo
            }
        )
        
        ;; Update issuer's balance
        (map-set credit-balances tx-sender (+ issuer-balance amount))
        
        ;; Update business relationship
        (update-business-relationship tx-sender recipient amount false)
        
        ;; Update counters
        (var-set next-credit-id (+ credit-id u1))
        (var-set total-credits-issued (+ (var-get total-credits-issued) u1))
        
        (ok credit-id)
    )
)

;; Redeem a trade credit
(define-public (redeem-credit (credit-id uint))
    (begin
        (asserts! (credit-exists credit-id) ERR-CREDIT-NOT-FOUND)
        (match (map-get? trade-credits credit-id)
            credit-data
                (let
                    (
                        (issuer (get issuer credit-data))
                        (recipient (get recipient credit-data))
                        (amount (get amount credit-data))
                        (issuer-balance (get-credit-balance issuer))
                    )
                    
                    ;; Validations
                    (asserts! (is-eq tx-sender recipient) ERR-UNAUTHORIZED-ACCESS)
                    (asserts! (not (get redeemed credit-data)) ERR-CREDIT-ALREADY-REDEEMED)
                    (asserts! (>= (get expires-at credit-data) block-height) ERR-CREDIT-EXPIRED)
                    (asserts! (>= issuer-balance amount) ERR-INSUFFICIENT-BALANCE)
                    
                    ;; Mark credit as redeemed
                    (map-set trade-credits credit-id
                        (merge credit-data {redeemed: true, redeemed-at: (some block-height)})
                    )
                    
                    ;; Update issuer's balance
                    (map-set credit-balances issuer (- issuer-balance amount))
                    
                    ;; Update business relationship
                    (update-business-relationship issuer recipient amount true)
                    
                    ;; Update counter
                    (var-set total-credits-redeemed (+ (var-get total-credits-redeemed) u1))
                    
                    (ok true)
                )
            ERR-CREDIT-NOT-FOUND
        )
    )
)

;; Transfer credit to another business (partial redemption and re-issuance)
(define-public (transfer-credit (credit-id uint) (new-recipient principal) (transfer-amount uint))
    (begin
        (asserts! (credit-exists credit-id) ERR-CREDIT-NOT-FOUND)
        (match (map-get? trade-credits credit-id)
            credit-data
                (let
                    (
                        (original-amount (get amount credit-data))
                        (remaining-amount (- original-amount transfer-amount))
                    )
                    
                    ;; Validations
                    (asserts! (is-eq tx-sender (get recipient credit-data)) ERR-UNAUTHORIZED-ACCESS)
                    (asserts! (is-business-verified new-recipient) ERR-BUSINESS-NOT-VERIFIED)
                    (asserts! (not (is-eq tx-sender new-recipient)) ERR-SELF-CREDIT-PROHIBITED)
                    (asserts! (not (get redeemed credit-data)) ERR-CREDIT-ALREADY-REDEEMED)
                    (asserts! (>= (get expires-at credit-data) block-height) ERR-CREDIT-EXPIRED)
                    (asserts! (> transfer-amount u0) ERR-INVALID-AMOUNT)
                    (asserts! (<= transfer-amount original-amount) ERR-INVALID-AMOUNT)
                    
                    ;; If transferring full amount, just change recipient
                    (if (is-eq transfer-amount original-amount)
                        (begin
                            (map-set trade-credits credit-id
                                (merge credit-data {recipient: new-recipient})
                            )
                            (ok credit-id)
                        )
                        ;; If partial transfer, update original and create new credit
                        (let
                            (
                                (new-credit-id (var-get next-credit-id))
                                (validity-remaining (- (get expires-at credit-data) block-height))
                            )
                            
                            ;; Update original credit with remaining amount
                            (map-set trade-credits credit-id
                                (merge credit-data {amount: remaining-amount})
                            )
                            
                            ;; Create new credit for transferred amount
                            (map-set trade-credits new-credit-id
                                {
                                    issuer: (get issuer credit-data),
                                    recipient: new-recipient,
                                    amount: transfer-amount,
                                    issued-at: block-height,
                                    expires-at: (get expires-at credit-data),
                                    redeemed: false,
                                    redeemed-at: none,
                                    memo: "Transferred credit"
                                }
                            )
                            
                            ;; Update counter
                            (var-set next-credit-id (+ new-credit-id u1))
                            
                            (ok new-credit-id)
                        )
                    )
                )
            ERR-CREDIT-NOT-FOUND
        )
    )
)

;; Cancel an unredeemed credit (only issuer can cancel)
(define-public (cancel-credit (credit-id uint))
    (begin
        (asserts! (credit-exists credit-id) ERR-CREDIT-NOT-FOUND)
        (match (map-get? trade-credits credit-id)
            credit-data
                (let
                    (
                        (issuer (get issuer credit-data))
                        (amount (get amount credit-data))
                        (issuer-balance (get-credit-balance issuer))
                    )
                    
                    ;; Validations
                    (asserts! (is-eq tx-sender issuer) ERR-UNAUTHORIZED-ACCESS)
                    (asserts! (not (get redeemed credit-data)) ERR-CREDIT-ALREADY-REDEEMED)
                    
                    ;; Mark as redeemed (cancelled)
                    (map-set trade-credits credit-id
                        (merge credit-data {redeemed: true, redeemed-at: (some block-height)})
                    )
                    
                    ;; Return amount to issuer's available balance
                    (map-set credit-balances issuer (- issuer-balance amount))
                    
                    (ok true)
                )
            ERR-CREDIT-NOT-FOUND
        )
    )
)