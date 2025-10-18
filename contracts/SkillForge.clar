;; SkillForge - Professional skills validation and marketplace platform
(define-data-var skills-validator principal tx-sender)
(define-data-var total-skill-endorsements uint u0)
(define-data-var validation-bonus uint u60) ;; bonus per skill endorsement
(define-data-var last-validation-cycle uint u0)

(define-map professional-skills principal uint)
(define-map skill-specializations principal (string-utf8 64))
(define-map certified-skills (string-utf8 64) bool)

;; Error codes
(define-constant err-unauthorized-validator (err u10100))
(define-constant err-validator-already-registered (err u10101))
(define-constant err-invalid-endorsement-count (err u10102))
(define-constant err-no-validation-rewards (err u10103))
(define-constant err-no-skill-endorsements (err u10104))
(define-constant err-invalid-skill (err u10105))
(define-constant err-skill-not-certified (err u10106))

;; Verify skills validator authorization
(define-private (is-skills-validator (caller principal))
  (begin
    (asserts! (is-eq caller (var-get skills-validator)) err-unauthorized-validator)
    (ok true)))

;; Initialize skills marketplace network
(define-public (launch-skills-marketplace (validator principal))
  (begin
    (asserts! (is-none (map-get? professional-skills validator)) err-validator-already-registered)
    (var-set skills-validator validator)
    (ok "SkillForge professional marketplace launched")))

;; Certify professional skill
(define-public (certify-professional-skill (skill (string-utf8 64)))
  (begin
    (try! (is-skills-validator tx-sender))
    (asserts! (> (len skill) u0) err-invalid-skill)
    (map-set certified-skills skill true)
    (ok "Professional skill certified for marketplace")))

;; Record skill endorsement
(define-public (record-skill-endorsement (endorsement-count uint) (skill (string-utf8 64)))
  (begin
    (asserts! (> endorsement-count u0) err-invalid-endorsement-count)
    (asserts! (default-to false (map-get? certified-skills skill)) err-skill-not-certified)
    
    (let ((current-endorsements (default-to u0 (map-get? professional-skills tx-sender))))
      (map-set professional-skills tx-sender (+ current-endorsements endorsement-count))
      (map-set skill-specializations tx-sender skill)
      (var-set total-skill-endorsements (+ (var-get total-skill-endorsements) endorsement-count))
      (ok (+ current-endorsements endorsement-count)))))

;; Execute validation cycle
(define-public (execute-validation-cycle)
  (begin
    (try! (is-skills-validator tx-sender))
    (let ((current-cycle (+ (var-get last-validation-cycle) u1))
          (total-endorsements (var-get total-skill-endorsements)))
      (asserts! (> total-endorsements (var-get last-validation-cycle)) err-no-validation-rewards)
      
      (let ((validation-reward-pool (* (var-get validation-bonus) total-endorsements)))
        (var-set last-validation-cycle current-cycle)
        (ok validation-reward-pool)))))

;; Claim skill validation rewards
(define-public (claim-skill-rewards)
  (begin
    (let ((skill-endorsements (default-to u0 (map-get? professional-skills tx-sender))))
      (asserts! (> skill-endorsements u0) err-no-skill-endorsements)
      
      (let ((total-endorsements (var-get total-skill-endorsements))
            (base-validation-rewards (* (var-get validation-bonus) skill-endorsements))
            (endorsement-ratio (/ (* skill-endorsements u100000) total-endorsements)))
        
        (let ((final-validation-rewards (/ (* endorsement-ratio base-validation-rewards) u100000)))
          (map-delete professional-skills tx-sender)
          (map-delete skill-specializations tx-sender)
          (var-set total-skill-endorsements (- (var-get total-skill-endorsements) skill-endorsements))
          (ok (+ skill-endorsements final-validation-rewards)))))))

;; Read-only functions
(define-read-only (get-professional-skills (professional principal))
  (default-to u0 (map-get? professional-skills professional)))

(define-read-only (get-skill-specialization (professional principal))
  (map-get? skill-specializations professional))

(define-read-only (get-total-skill-endorsements)
  (var-get total-skill-endorsements))

(define-read-only (is-skill-certified (skill (string-utf8 64)))
  (default-to false (map-get? certified-skills skill)))