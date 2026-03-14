;; title: chicken_hatchery_registry
;; version: 1.0.0
;; summary: Smart contract for Chicken Hatchery Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-ALREADY-EXISTS u409)
(define-constant ERR-INVALID-INPUT u400)

(define-map hatcheries
  { hatchery-id: uint }
  { owner: principal, name: (string-ascii 100), location: (string-ascii 100), capacity: uint, created-at: uint }
)

(define-map hatch-batches
  { batch-id: uint, hatchery-id: uint }
  { breed: (string-ascii 50), egg-count: uint, hatch-date: uint, status: (string-ascii 20) }
)

(define-map hatchery-inventory
  { hatchery-id: uint }
  { chicks-available: uint, total-hatched: uint, last-updated: uint }
)

(define-data-var next-hatchery-id uint u1)
(define-data-var next-batch-id uint u1)

(define-public (register-hatchery (name (string-ascii 100)) (location (string-ascii 100)) (capacity uint))
  (let ((hatchery-id (var-get next-hatchery-id)))
    (if (> capacity u0)
      (begin
        (map-set hatcheries
          { hatchery-id: hatchery-id }
          { owner: tx-sender, name: name, location: location, capacity: capacity, created-at: burn-block-height }
        )
        (map-set hatchery-inventory
          { hatchery-id: hatchery-id }
          { chicks-available: u0, total-hatched: u0, last-updated: burn-block-height }
        )
        (var-set next-hatchery-id (+ hatchery-id u1))
        (ok hatchery-id)
      )
      (err ERR-INVALID-INPUT)
    )
  )
)

(define-public (start-hatch-batch (hatchery-id uint) (breed (string-ascii 50)) (egg-count uint))
  (let ((hatchery (map-get? hatcheries { hatchery-id: hatchery-id })))
    (if (is-some hatchery)
      (if (is-eq (get owner (unwrap-panic hatchery)) tx-sender)
        (let ((batch-id (var-get next-batch-id)))
          (map-set hatch-batches
            { batch-id: batch-id, hatchery-id: hatchery-id }
            { breed: breed, egg-count: egg-count, hatch-date: (+ burn-block-height u1440), status: "incubating" }
          )
          (var-set next-batch-id (+ batch-id u1))
          (ok batch-id)
        )
        (err ERR-UNAUTHORIZED)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (complete-hatch (batch-id uint) (hatchery-id uint) (chicks-hatched uint))
  (let ((batch (map-get? hatch-batches { batch-id: batch-id, hatchery-id: hatchery-id }))
        (hatchery (map-get? hatcheries { hatchery-id: hatchery-id }))
        (inventory (map-get? hatchery-inventory { hatchery-id: hatchery-id })))
    (if (and (is-some batch) (is-some hatchery))
      (if (is-eq (get owner (unwrap-panic hatchery)) tx-sender)
        (begin
          (map-set hatch-batches
            { batch-id: batch-id, hatchery-id: hatchery-id }
            (merge (unwrap-panic batch) { status: "completed" })
          )
          (map-set hatchery-inventory
            { hatchery-id: hatchery-id }
            { chicks-available: (+ (get chicks-available (unwrap-panic inventory)) chicks-hatched),
              total-hatched: (+ (get total-hatched (unwrap-panic inventory)) chicks-hatched),
              last-updated: burn-block-height }
          )
          (ok u1)
        )
        (err ERR-UNAUTHORIZED)
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-public (sell-chicks (hatchery-id uint) (quantity uint))
  (let ((inventory (map-get? hatchery-inventory { hatchery-id: hatchery-id })))
    (if (is-some inventory)
      (let ((available (get chicks-available (unwrap-panic inventory))))
        (if (>= available quantity)
          (begin
            (map-set hatchery-inventory
              { hatchery-id: hatchery-id }
              { chicks-available: (- available quantity),
                total-hatched: (get total-hatched (unwrap-panic inventory)),
                last-updated: burn-block-height }
            )
            (ok u1)
          )
          (err ERR-INVALID-INPUT)
        )
      )
      (err ERR-NOT-FOUND)
    )
  )
)

(define-read-only (get-hatchery (hatchery-id uint))
  (map-get? hatcheries { hatchery-id: hatchery-id })
)

(define-read-only (get-hatchery-inventory (hatchery-id uint))
  (map-get? hatchery-inventory { hatchery-id: hatchery-id })
)

(define-read-only (get-batch-status (batch-id uint) (hatchery-id uint))
  (map-get? hatch-batches { batch-id: batch-id, hatchery-id: hatchery-id })
)
