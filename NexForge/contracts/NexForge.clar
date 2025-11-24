;; NexForge - ERC-721 equivalent NFT contract for Stacks blockchain
;; An industrial token system with minting, logistics, and supply chain trading

;; Define the NFT
(define-non-fungible-token nex-token uint)

;; Constants
(define-constant prime-ops tx-sender)
(define-constant err-ops-only (err u100))
(define-constant err-not-token-holder (err u101))
(define-constant err-token-not-minted (err u102))
(define-constant err-ops-locked (err u103))
(define-constant err-stock-exceeded (err u104))
(define-constant err-run-limit-exceeded (err u105))
(define-constant err-ops-offline (err u106))
(define-constant err-invalid-cut (err u107))
(define-constant err-token-exists (err u108))
(define-constant err-insufficient-units (err u109))
(define-constant err-move-blocked (err u110))

;; Data variables
(define-data-var last-token-id uint u0)
(define-data-var ops-base-uri (string-ascii 256) "https://api.nexforge.tech/tokens/")
(define-data-var ops-locked bool false)
(define-data-var stock-limit uint u10000)
(define-data-var ops-active bool true)
(define-data-var cut-rate uint u500) ;; 5% = 500 basis points
(define-data-var ops-treasury principal tx-sender)
(define-data-var unit-cost uint u0) ;; Price in microSTX

;; Data maps
(define-map token-data uint {
    sku: (string-ascii 64),
    line: (string-ascii 256),
    dept: (string-ascii 256),
    attrs: (string-ascii 512)
})

(define-map move-grants {holder: principal, mover: principal} bool)
(define-map token-agents uint principal)
(define-map holder-token-count principal uint)
(define-map ops-members principal bool)
(define-map token-ask uint uint)
(define-map token-lock uint bool)

;; Private functions
(define-private (is-token-holder (token-id uint) (user principal))
    (is-eq user (unwrap! (nft-get-owner? nex-token token-id) false)))

(define-private (is-move-granted (holder principal) (mover principal))
    (default-to false (map-get? move-grants {holder: holder, mover: mover})))

(define-private (is-token-agent (token-id uint) (user principal))
    (match (map-get? token-agents token-id)
        agent (is-eq agent user)
        false))

(define-private (is-ops-member (user principal))
    (default-to false (map-get? ops-members user)))

(define-private (update-holder-token-count (holder principal) (delta int))
    (let ((current-count (default-to u0 (map-get? holder-token-count holder))))
        (if (> delta 0)
            (map-set holder-token-count holder (+ current-count (to-uint delta)))
            (map-set holder-token-count holder (if (>= current-count (to-uint (- delta))) 
                                                (- current-count (to-uint (- delta))) 
                                                u0)))))

(define-private (calculate-cut (ask uint))
    (/ (* ask (var-get cut-rate)) u10000))

(define-private (add-ops-member-helper (user principal))
    (map-set ops-members user true))

;; Read-only functions
(define-read-only (get-last-token-id)
    (ok (var-get last-token-id)))

(define-read-only (get-token-uri (token-id uint))
    (ok (concat (var-get ops-base-uri) "token")))

(define-read-only (get-token-holder (token-id uint))
    (ok (nft-get-owner? nex-token token-id)))

(define-read-only (get-token-data (token-id uint))
    (map-get? token-data token-id))

(define-read-only (get-stock-limit)
    (ok (var-get stock-limit)))

(define-read-only (get-ops-base-uri)
    (ok (var-get ops-base-uri)))

(define-read-only (get-ops-status)
    (ok (var-get ops-active)))

(define-read-only (get-cut-info)
    (ok {rate: (var-get cut-rate), treasury: (var-get ops-treasury)}))

(define-read-only (get-unit-cost)
    (ok (var-get unit-cost)))

(define-read-only (token-balance-of (holder principal))
    (ok (default-to u0 (map-get? holder-token-count holder))))

(define-read-only (get-token-agent (token-id uint))
    (map-get? token-agents token-id))

(define-read-only (is-move-for-all (holder principal) (mover principal))
    (is-move-granted holder mover))

(define-read-only (total-tokens-minted)
    (ok (var-get last-token-id)))

(define-read-only (get-token-ask (token-id uint))
    (map-get? token-ask token-id))

(define-read-only (is-token-lock-active (token-id uint))
    (default-to false (map-get? token-lock token-id)))

;; Public functions

;; Mint a new token NFT (ops only)
(define-public (mint-token (recipient principal) (sku (string-ascii 64)) (line (string-ascii 256)) (dept (string-ascii 256)) (attrs (string-ascii 512)))
    (let 
        (
            (token-id (+ (var-get last-token-id) u1))
            (mint-cost (var-get unit-cost))
        )
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (asserts! (var-get ops-active) err-ops-offline)
        (asserts! (<= token-id (var-get stock-limit)) err-stock-exceeded)
        (if (> mint-cost u0)
            (try! (stx-transfer? mint-cost tx-sender (var-get ops-treasury)))
            true)
        (try! (nft-mint? nex-token token-id recipient))
        (map-set token-data token-id {
            sku: sku,
            line: line, 
            dept: dept,
            attrs: attrs
        })
        (update-holder-token-count recipient 1)
        (var-set last-token-id token-id)
        (ok token-id)))

;; Public token minting (for ops members or open ops)
(define-public (public-mint-token (sku (string-ascii 64)) (line (string-ascii 256)) (dept (string-ascii 256)) (attrs (string-ascii 512)))
    (let 
        (
            (token-id (+ (var-get last-token-id) u1))
            (mint-cost (var-get unit-cost))
        )
        (asserts! (var-get ops-active) err-ops-offline)
        (asserts! (or (is-ops-member tx-sender) (is-eq (var-get unit-cost) u0)) err-ops-only)
        (asserts! (<= token-id (var-get stock-limit)) err-stock-exceeded)
        (if (> mint-cost u0)
            (try! (stx-transfer? mint-cost tx-sender (var-get ops-treasury)))
            true)
        (try! (nft-mint? nex-token token-id tx-sender))
        (map-set token-data token-id {
            sku: sku,
            line: line, 
            dept: dept,
            attrs: attrs
        })
        (update-holder-token-count tx-sender 1)
        (var-set last-token-id token-id)
        (ok token-id)))

;; Move token NFT (enhanced with lock check)
(define-public (move-token (token-id uint) (sender principal) (recipient principal))
    (begin
        (asserts! (var-get ops-active) err-ops-offline)
        (asserts! (not (is-token-lock-active token-id)) err-move-blocked)
        (asserts! (or (is-token-holder token-id tx-sender) 
                     (is-move-granted sender tx-sender)
                     (is-token-agent token-id tx-sender))
                 err-not-token-holder)
        (update-holder-token-count sender -1)
        (update-holder-token-count recipient 1)
        (map-delete token-agents token-id)
        (nft-transfer? nex-token token-id sender recipient)))

;; Safe move with data
(define-public (safe-move-token (token-id uint) (sender principal) (recipient principal) (data (buff 34)))
    (begin
        (try! (move-token token-id sender recipient))
        (print data)
        (ok true)))

;; Authorize specific token
(define-public (authorize-token-agent (token-id uint) (delegate principal))
    (let ((holder (unwrap! (nft-get-owner? nex-token token-id) err-token-not-minted)))
        (asserts! (is-eq tx-sender holder) err-not-token-holder)
        (ok (map-set token-agents token-id delegate))))

;; Set move authorization
(define-public (set-move-grant (mover principal) (granted bool))
    (ok (map-set move-grants {holder: tx-sender, mover: mover} granted)))

;; Burn token
(define-public (burn-token (token-id uint))
    (let ((holder (unwrap! (nft-get-owner? nex-token token-id) err-token-not-minted)))
        (asserts! (is-eq tx-sender holder) err-not-token-holder)
        (asserts! (not (is-token-lock-active token-id)) err-move-blocked)
        (update-holder-token-count holder -1)
        (map-delete token-data token-id)
        (map-delete token-agents token-id)
        (map-delete token-ask token-id)
        (map-delete token-lock token-id)
        (nft-burn? nex-token token-id holder)))

;; Marketplace functions
(define-public (list-token (token-id uint) (price uint))
    (let ((holder (unwrap! (nft-get-owner? nex-token token-id) err-token-not-minted)))
        (asserts! (is-eq tx-sender holder) err-not-token-holder)
        (asserts! (> price u0) err-invalid-cut)
        (ok (map-set token-ask token-id price))))

(define-public (unlist-token (token-id uint))
    (let ((holder (unwrap! (nft-get-owner? nex-token token-id) err-token-not-minted)))
        (asserts! (is-eq tx-sender holder) err-not-token-holder)
        (ok (map-delete token-ask token-id))))

(define-public (buy-token (token-id uint))
    (let 
        (
            (holder (unwrap! (nft-get-owner? nex-token token-id) err-token-not-minted))
            (sale-price (unwrap! (map-get? token-ask token-id) err-token-not-minted))
            (platform-cut (calculate-cut sale-price))
            (holder-payment (- sale-price platform-cut))
        )
        (asserts! (not (is-eq tx-sender holder)) err-not-token-holder)
        (try! (stx-transfer? platform-cut tx-sender (var-get ops-treasury)))
        (try! (stx-transfer? holder-payment tx-sender holder))
        (try! (move-token token-id holder tx-sender))
        (map-delete token-ask token-id)
        (ok true)))

;; Admin functions

(define-public (pause-ops)
    (begin
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (ok (var-set ops-active false))))

(define-public (resume-ops)
    (begin
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (ok (var-set ops-active true))))

(define-public (set-unit-cost (new-cost uint))
    (begin
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (ok (var-set unit-cost new-cost))))

(define-public (add-ops-member (user principal))
    (begin
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (ok (map-set ops-members user true))))

(define-public (remove-ops-member (user principal))
    (begin
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (ok (map-delete ops-members user))))

(define-public (batch-add-members (users (list 50 principal)))
    (begin
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (ok (map add-ops-member-helper users))))

(define-public (activate-lock (token-id uint))
    (let ((holder (unwrap! (nft-get-owner? nex-token token-id) err-token-not-minted)))
        (asserts! (is-eq tx-sender holder) err-not-token-holder)
        (ok (map-set token-lock token-id true))))

(define-public (deactivate-lock (token-id uint))
    (let ((holder (unwrap! (nft-get-owner? nex-token token-id) err-token-not-minted)))
        (asserts! (is-eq tx-sender holder) err-not-token-holder)
        (ok (map-delete token-lock token-id))))

(define-public (set-cut-rate (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (asserts! (<= new-rate u2000) err-invalid-cut)
        (ok (var-set cut-rate new-rate))))

(define-public (set-ops-treasury (new-treasury principal))
    (begin
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (ok (var-set ops-treasury new-treasury))))

(define-public (emergency-withdraw)
    (begin
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (let ((balance (stx-get-balance (as-contract tx-sender))))
            (if (> balance u0)
                (match (stx-transfer? balance (as-contract tx-sender) prime-ops)
                    success (ok balance)
                    error (err error))
                (ok u0)))))

(define-public (set-ops-base-uri (new-uri (string-ascii 256)))
    (begin
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (asserts! (not (var-get ops-locked)) err-ops-locked)
        (ok (var-set ops-base-uri new-uri))))

(define-public (lock-ops)
    (begin
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (ok (var-set ops-locked true))))

(define-public (set-stock-limit (new-limit uint))
    (begin
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (ok (var-set stock-limit new-limit))))

(define-public (batch-mint (recipient principal) (count uint) (base-sku (string-ascii 50)) (line (string-ascii 256)) (dept (string-ascii 256)))
    (begin
        (asserts! (is-eq tx-sender prime-ops) err-ops-only)
        (asserts! (<= count u10) err-run-limit-exceeded)
        (asserts! (<= (+ (var-get last-token-id) count) (var-get stock-limit)) err-stock-exceeded)
        (fold batch-mint-fold (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) {
            recipient: recipient,
            base-sku: base-sku,
            line: line,
            dept: dept,
            count: count,
            current: u0,
            success: true
        })
        (ok count)))

(define-private (batch-mint-fold (n uint) (data {recipient: principal, base-sku: (string-ascii 50), line: (string-ascii 256), dept: (string-ascii 256), count: uint, current: uint, success: bool}))
    (if (and (get success data) (<= (+ (get current data) u1) (get count data)))
        (let ((token-sku (default-to "Token" (as-max-len? (concat (get base-sku data) " ") u64))))
            (match (mint-token (get recipient data) token-sku (get line data) (get dept data) "")
                success (merge data {current: (+ (get current data) u1)})
                error (merge data {success: false})))
        data))

;; Initialize contract
(begin
    (print "NexForge NFT contract deployed successfully")
    (print {prime-ops: prime-ops, stock-limit: (var-get stock-limit)}))