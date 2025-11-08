;; Food Allergen Manager
;; Comprehensive smart contract for tracking ingredient allergens, managing cross-contamination protocols,
;; notifying customers, training staff, and ensuring food safety compliance

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))

;; Data Variables
(define-data-var ingredient-id-nonce uint u0)
(define-data-var menu-item-id-nonce uint u0)
(define-data-var notification-id-nonce uint u0)

;; Allergen types
(define-constant allergen-peanuts u1)
(define-constant allergen-tree-nuts u2)
(define-constant allergen-milk u3)
(define-constant allergen-eggs u4)
(define-constant allergen-fish u5)
(define-constant allergen-shellfish u6)
(define-constant allergen-soy u7)
(define-constant allergen-wheat u8)
(define-constant allergen-sesame u9)

;; Data Maps

;; Restaurant registry
(define-map restaurants
    { restaurant-id: principal }
    {
        name: (string-ascii 100),
        location: (string-ascii 150),
        is-authorized: bool,
        staff-trained: uint,
        incidents-reported: uint
    }
)

;; Ingredient allergen database
(define-map ingredients
    { ingredient-id: uint }
    {
        name: (string-ascii 100),
        restaurant: principal,
        allergen-flags: (list 10 uint),
        supplier: (string-ascii 100),
        cross-contamination-risk: uint,
        last-updated: uint
    }
)

;; Menu items with allergen information
(define-map menu-items
    { menu-item-id: uint }
    {
        restaurant: principal,
        item-name: (string-ascii 100),
        ingredient-ids: (list 20 uint),
        known-allergens: (list 10 uint),
        preparation-notes: (string-ascii 300),
        cross-contamination-protocol: (string-ascii 200)
    }
)

;; Staff allergen training records
(define-map staff-training
    { staff-id: principal }
    {
        restaurant: principal,
        name: (string-ascii 100),
        training-date: uint,
        certification-expiry: uint,
        is-certified: bool,
        training-level: uint
    }
)

;; Customer allergen alerts
(define-map customer-notifications
    { notification-id: uint }
    {
        customer: principal,
        restaurant: principal,
        menu-item-id: uint,
        allergens-detected: (list 10 uint),
        notification-date: uint,
        acknowledged: bool
    }
)

;; Cross-contamination protocols
(define-map contamination-protocols
    { restaurant: principal, protocol-id: uint }
    {
        protocol-name: (string-ascii 100),
        description: (string-ascii 300),
        equipment-cleaning: (string-ascii 200),
        staff-procedures: (string-ascii 200),
        last-review: uint
    }
)

;; Incident reports
(define-map allergen-incidents
    { restaurant: principal, incident-id: uint }
    {
        incident-date: uint,
        customer: (optional principal),
        menu-item-id: uint,
        allergen-involved: uint,
        severity: uint,
        corrective-action: (string-ascii 300),
        resolved: bool
    }
)

;; Read-only functions

(define-read-only (get-restaurant (restaurant principal))
    (map-get? restaurants { restaurant-id: restaurant })
)

(define-read-only (get-ingredient (id uint))
    (map-get? ingredients { ingredient-id: id })
)

(define-read-only (get-menu-item (id uint))
    (map-get? menu-items { menu-item-id: id })
)

(define-read-only (get-staff-training (staff principal))
    (map-get? staff-training { staff-id: staff })
)

(define-read-only (get-notification (id uint))
    (map-get? customer-notifications { notification-id: id })
)

(define-read-only (is-restaurant-authorized (restaurant principal))
    (match (get-restaurant restaurant)
        restaurant-data (get is-authorized restaurant-data)
        false
    )
)

(define-read-only (is-staff-certified (staff principal))
    (match (get-staff-training staff)
        training-data (and 
            (get is-certified training-data)
            (> (get certification-expiry training-data) stacks-block-height)
        )
        false
    )
)

;; Public functions

;; Register restaurant
(define-public (register-restaurant
    (restaurant principal)
    (name (string-ascii 100))
    (location (string-ascii 150)))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set restaurants
            { restaurant-id: restaurant }
            {
                name: name,
                location: location,
                is-authorized: true,
                staff-trained: u0,
                incidents-reported: u0
            }
        ))
    )
)

;; Add ingredient with allergen data
(define-public (add-ingredient
    (name (string-ascii 100))
    (allergens (list 10 uint))
    (supplier (string-ascii 100))
    (contamination-risk uint))
    (let
        (
            (ingredient-id (+ (var-get ingredient-id-nonce) u1))
        )
        (asserts! (is-restaurant-authorized tx-sender) err-unauthorized)
        
        (map-set ingredients
            { ingredient-id: ingredient-id }
            {
                name: name,
                restaurant: tx-sender,
                allergen-flags: allergens,
                supplier: supplier,
                cross-contamination-risk: contamination-risk,
                last-updated: stacks-block-height
            }
        )
        
        (var-set ingredient-id-nonce ingredient-id)
        (ok ingredient-id)
    )
)

;; Create menu item with allergen info
(define-public (create-menu-item
    (item-name (string-ascii 100))
    (ingredient-ids (list 20 uint))
    (allergens (list 10 uint))
    (prep-notes (string-ascii 300))
    (protocol (string-ascii 200)))
    (let
        (
            (menu-item-id (+ (var-get menu-item-id-nonce) u1))
        )
        (asserts! (is-restaurant-authorized tx-sender) err-unauthorized)
        
        (map-set menu-items
            { menu-item-id: menu-item-id }
            {
                restaurant: tx-sender,
                item-name: item-name,
                ingredient-ids: ingredient-ids,
                known-allergens: allergens,
                preparation-notes: prep-notes,
                cross-contamination-protocol: protocol
            }
        )
        
        (var-set menu-item-id-nonce menu-item-id)
        (ok menu-item-id)
    )
)

;; Record staff training
(define-public (record-staff-training
    (staff principal)
    (name (string-ascii 100))
    (expiry-blocks uint)
    (level uint))
    (begin
        (asserts! (is-restaurant-authorized tx-sender) err-unauthorized)
        
        (map-set staff-training
            { staff-id: staff }
            {
                restaurant: tx-sender,
                name: name,
                training-date: stacks-block-height,
                certification-expiry: (+ stacks-block-height expiry-blocks),
                is-certified: true,
                training-level: level
            }
        )
        
        (match (get-restaurant tx-sender)
            restaurant-data
            (map-set restaurants
                { restaurant-id: tx-sender }
                (merge restaurant-data {
                    staff-trained: (+ (get staff-trained restaurant-data) u1)
                })
            )
            false
        )
        
        (ok true)
    )
)

;; Send allergen notification to customer
(define-public (notify-customer
    (customer principal)
    (menu-item-id uint)
    (allergens (list 10 uint)))
    (let
        (
            (notification-id (+ (var-get notification-id-nonce) u1))
        )
        (asserts! (is-restaurant-authorized tx-sender) err-unauthorized)
        
        (map-set customer-notifications
            { notification-id: notification-id }
            {
                customer: customer,
                restaurant: tx-sender,
                menu-item-id: menu-item-id,
                allergens-detected: allergens,
                notification-date: stacks-block-height,
                acknowledged: false
            }
        )
        
        (var-set notification-id-nonce notification-id)
        (ok notification-id)
    )
)

;; Customer acknowledges allergen notification
(define-public (acknowledge-notification (notification-id uint))
    (match (get-notification notification-id)
        notification-data
        (begin
            (asserts! (is-eq (get customer notification-data) tx-sender) err-unauthorized)
            (ok (map-set customer-notifications
                { notification-id: notification-id }
                (merge notification-data { acknowledged: true })
            ))
        )
        err-not-found
    )
)

;; Report allergen incident
(define-public (report-incident
    (menu-item-id uint)
    (allergen uint)
    (severity uint)
    (corrective-action (string-ascii 300)))
    (let
        (
            (incident-count (match (get-restaurant tx-sender)
                restaurant-data (get incidents-reported restaurant-data)
                u0
            ))
            (incident-id (+ incident-count u1))
        )
        (asserts! (is-restaurant-authorized tx-sender) err-unauthorized)
        
        (map-set allergen-incidents
            { restaurant: tx-sender, incident-id: incident-id }
            {
                incident-date: stacks-block-height,
                customer: none,
                menu-item-id: menu-item-id,
                allergen-involved: allergen,
                severity: severity,
                corrective-action: corrective-action,
                resolved: false
            }
        )
        
        (match (get-restaurant tx-sender)
            restaurant-data
            (map-set restaurants
                { restaurant-id: tx-sender }
                (merge restaurant-data {
                    incidents-reported: incident-id
                })
            )
            false
        )
        
        (ok incident-id)
    )
)

;; Update ingredient allergen data
(define-public (update-ingredient-allergens
    (ingredient-id uint)
    (new-allergens (list 10 uint)))
    (match (get-ingredient ingredient-id)
        ingredient-data
        (begin
            (asserts! (is-eq (get restaurant ingredient-data) tx-sender) err-unauthorized)
            (ok (map-set ingredients
                { ingredient-id: ingredient-id }
                (merge ingredient-data {
                    allergen-flags: new-allergens,
                    last-updated: stacks-block-height
                })
            ))
        )
        err-not-found
    )
)
