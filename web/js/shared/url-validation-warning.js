/**
 * URL Validation Warning Banner
 * Feature: 004-kpi
 * Task: T008b
 * Created: 2025-10-15
 *
 * Displays warnings when invalid URL parameters are detected (FR-007.3).
 * Listens for 'filter:invalid-params' events from FilterManager.
 *
 * Constitution Principle IV: Dependency Minimization (NON-NEGOTIABLE)
 * - Zero external dependencies
 * - Vanilla JavaScript + Bootstrap classes for styling
 */

class URLValidationWarning {
    /**
     * Initialize URL validation warning system
     * @param {Object} options - Configuration options
     * @param {string} options.containerId - Container element ID (default: 'url-warning-container')
     * @param {number} options.autoHideDuration - Auto-hide after N milliseconds (0 = manual close only, default: 8000)
     * @param {string} options.position - Position: 'top', 'bottom' (default: 'top')
     */
    constructor(options = {}) {
        this.containerId = options.containerId || 'url-warning-container';
        this.autoHideDuration = options.autoHideDuration !== undefined ? options.autoHideDuration : 8000;
        this.position = options.position || 'top';

        this.warningElement = null;
        this.autoHideTimer = null;

        // Bind event listener
        this._boundHandleInvalidParams = this._handleInvalidParams.bind(this);
        window.addEventListener('filter:invalid-params', this._boundHandleInvalidParams);

        // Initialize container
        this._initContainer();
    }

    /**
     * Initialize warning container element
     * @private
     */
    _initContainer() {
        // Check if container already exists
        let container = document.getElementById(this.containerId);

        if (!container) {
            // Create container element
            container = document.createElement('div');
            container.id = this.containerId;
            container.className = `url-warning-container position-${this.position}`;
            container.style.cssText = `
                position: fixed;
                ${this.position === 'top' ? 'top: 0;' : 'bottom: 0;'}
                left: 0;
                right: 0;
                z-index: 9999;
                padding: 1rem;
                pointer-events: none;
            `;

            // Insert at top of body
            document.body.insertBefore(container, document.body.firstChild);
        }

        this.container = container;
    }

    /**
     * Handle filter:invalid-params event from FilterManager
     * @param {CustomEvent} event - Event with detail.message
     * @private
     */
    _handleInvalidParams(event) {
        const message = event.detail?.message || 'URL包含无效的筛选参数';
        this.show(message);
    }

    /**
     * Show warning banner with message
     * @param {string} message - Warning message to display
     * @param {string} type - Alert type: 'warning', 'danger', 'info' (default: 'warning')
     */
    show(message, type = 'warning') {
        // Clear existing warning
        this.hide();

        // Create warning element
        this.warningElement = document.createElement('div');
        this.warningElement.className = `alert alert-${type} alert-dismissible fade show shadow-sm`;
        this.warningElement.style.cssText = `
            pointer-events: auto;
            margin-bottom: 0;
            animation: slideDown 0.3s ease-out;
        `;

        // Warning content
        this.warningElement.innerHTML = `
            <div class="d-flex align-items-center">
                <i class="fas fa-exclamation-triangle me-2"></i>
                <div class="flex-grow-1">
                    <strong>参数警告：</strong> ${this._escapeHTML(message)}
                </div>
                <button type="button" class="btn-close" data-bs-dismiss="alert" aria-label="关闭"></button>
            </div>
        `;

        // Add to container
        this.container.appendChild(this.warningElement);

        // Auto-hide timer
        if (this.autoHideDuration > 0) {
            this.autoHideTimer = setTimeout(() => {
                this.hide();
            }, this.autoHideDuration);
        }

        // Manual close button
        const closeButton = this.warningElement.querySelector('.btn-close');
        if (closeButton) {
            closeButton.addEventListener('click', () => {
                this.hide();
            });
        }
    }

    /**
     * Hide warning banner
     */
    hide() {
        if (this.warningElement) {
            // Add fade-out animation
            this.warningElement.style.animation = 'slideUp 0.3s ease-in';

            setTimeout(() => {
                if (this.warningElement && this.warningElement.parentNode) {
                    this.warningElement.remove();
                }
                this.warningElement = null;
            }, 300);
        }

        // Clear auto-hide timer
        if (this.autoHideTimer) {
            clearTimeout(this.autoHideTimer);
            this.autoHideTimer = null;
        }
    }

    /**
     * Escape HTML to prevent XSS
     * @param {string} text - Text to escape
     * @returns {string} Escaped text
     * @private
     */
    _escapeHTML(text) {
        const div = document.createElement('div');
        div.textContent = text;
        return div.innerHTML;
    }

    /**
     * Destroy warning system and cleanup
     */
    destroy() {
        this.hide();
        window.removeEventListener('filter:invalid-params', this._boundHandleInvalidParams);

        if (this.container && this.container.parentNode) {
            this.container.remove();
        }
    }

    /**
     * Show custom warning (programmatic API)
     * @param {Object} options - Warning options
     * @param {string} options.message - Warning message
     * @param {string} options.type - Alert type ('warning', 'danger', 'info')
     * @param {number} options.duration - Override auto-hide duration (ms)
     */
    showCustom(options) {
        const { message, type = 'warning', duration } = options;

        // Temporarily override duration
        const originalDuration = this.autoHideDuration;
        if (duration !== undefined) {
            this.autoHideDuration = duration;
        }

        this.show(message, type);

        // Restore original duration
        this.autoHideDuration = originalDuration;
    }
}

// Add CSS animations
const style = document.createElement('style');
style.textContent = `
    @keyframes slideDown {
        from {
            opacity: 0;
            transform: translateY(-20px);
        }
        to {
            opacity: 1;
            transform: translateY(0);
        }
    }

    @keyframes slideUp {
        from {
            opacity: 1;
            transform: translateY(0);
        }
        to {
            opacity: 0;
            transform: translateY(-20px);
        }
    }

    .url-warning-container.position-bottom @keyframes slideDown {
        from {
            opacity: 0;
            transform: translateY(20px);
        }
        to {
            opacity: 1;
            transform: translateY(0);
        }
    }

    .url-warning-container.position-bottom @keyframes slideUp {
        from {
            opacity: 1;
            transform: translateY(0);
        }
        to {
            opacity: 0;
            transform: translateY(20px);
        }
    }
`;
document.head.appendChild(style);

// Export for ES6 modules
if (typeof module !== 'undefined' && module.exports) {
    module.exports = URLValidationWarning;
}

// Attach to window for non-module usage
if (typeof window !== 'undefined') {
    window.URLValidationWarning = URLValidationWarning;
}
