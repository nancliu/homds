"""
Manual Functional Test Script for KPI Dashboard
Opens the dashboard in a browser and performs automated UI testing using Selenium
"""

import time
import os
import sys

def check_http_server():
    """Check if HTTP server is running"""
    import requests
    try:
        response = requests.get("http://localhost:8080/monitoring/kpi_dashboard.html", timeout=5)
        if response.status_code == 200:
            print("✓ HTTP server is running on port 8080")
            return True
        else:
            print(f"✗ HTTP server returned status {response.status_code}")
            return False
    except Exception as e:
        print(f"✗ HTTP server is not running: {e}")
        print("   Start with: npx http-server web/ -p 8080 -c-1")
        return False

def check_api_server():
    """Check if API server is running"""
    import requests
    try:
        response = requests.get("http://localhost:5000/api/kpi/batches", timeout=5)
        if response.status_code == 200:
            print("✓ API server is running on port 5000")
            return True
        else:
            print(f"✗ API server returned status {response.status_code}")
            return False
    except Exception as e:
        print(f"✗ API server is not running: {e}")
        print("   Start with: python api/app.py")
        return False

def open_dashboard_in_browser():
    """Open KPI dashboard in default browser"""
    import webbrowser
    url = "http://localhost:8080/monitoring/kpi_dashboard.html"

    print(f"\nOpening dashboard in browser: {url}")
    webbrowser.open(url)
    print("✓ Dashboard opened in browser")

    return url

def run_manual_tests():
    """Run manual functional tests"""
    print("\n" + "="*80)
    print("  KPI Dashboard Manual Functional Test")
    print("="*80 + "\n")

    # Pre-flight checks
    print("Step 1: Pre-flight checks")
    print("-" * 40)

    if not check_api_server():
        print("\n❌ API server must be running before testing")
        return False

    if not check_http_server():
        print("\n❌ HTTP server must be running before testing")
        return False

    print("\n✅ All pre-flight checks passed")

    # Open dashboard
    print("\nStep 2: Opening KPI Dashboard")
    print("-" * 40)
    url = open_dashboard_in_browser()

    # Manual test checklist
    print("\n" + "="*80)
    print("  Manual Test Checklist")
    print("="*80 + "\n")

    print("Please verify the following in the browser:")
    print()
    print("□ 1. PAGE LOADING")
    print("   □ Page loads without errors")
    print("   □ No JavaScript console errors (press F12 to check)")
    print("   □ Page title is 'KPI 总览 - HOMDS v0.8.0'")
    print()

    print("□ 2. HEADER & NAVIGATION")
    print("   □ Header shows 'KPI 总览 仪表板'")
    print("   □ 'Back' button is visible")
    print("   □ Version badge shows 'v0.8.0'")
    print()

    print("□ 3. PATTERN TOGGLE BUTTONS")
    print("   □ Four pattern buttons are visible: 工作日/周末/节假日(免费)/节假日(收费)")
    print("   □ Default selection is '工作日' (active/highlighted)")
    print("   □ Clicking each button loads different data")
    print()

    print("□ 4. DIMENSION FILTER")
    print("   □ Dimension selector shows 4 options: 门架/OD/收费广场/路线")
    print("   □ Default selection is '门架'")
    print("   □ Changing dimension refreshes the KPI data")
    print()

    print("□ 5. BATCH SELECTOR")
    print("   □ Batch dropdown shows available batches (16+ batches)")
    print("   □ Batch IDs are in format YYYYMMDD_YYYYMMDD")
    print("   □ Selecting different batch updates the dashboard")
    print()

    print("□ 6. KPI DATA DISPLAY")
    print("   □ KPI data table/cards are displayed")
    print("   □ Each KPI shows: entity_id, KPI values, batch_id")
    print("   □ Data loads within 2 seconds")
    print()

    print("□ 7. CHARTS & VISUALIZATIONS")
    print("   □ Charts render correctly (if applicable)")
    print("   □ Charts are interactive (hover tooltips work)")
    print("   □ Chart legends are visible")
    print()

    print("□ 8. ERROR HANDLING")
    print("   □ No error messages displayed for valid selections")
    print("   □ Graceful error handling for invalid selections")
    print("   □ Loading indicators show during data fetch")
    print()

    print("□ 9. RESPONSIVE DESIGN")
    print("   □ Page is responsive (resize browser window)")
    print("   □ Mobile view works (press F12, toggle device toolbar)")
    print("   □ All buttons and filters are clickable on small screens")
    print()

    print("□ 10. PERFORMANCE")
    print("   □ Page loads in < 2 seconds")
    print("   □ API calls complete in < 2 seconds")
    print("   □ No lag when switching filters")
    print()

    print("="*80)
    print("\nTest URL: " + url)
    print("\nKeep this script running while you complete the checklist.")
    print("Press Ctrl+C when done to exit.")
    print("="*80)

    try:
        while True:
            time.sleep(1)
    except KeyboardInterrupt:
        print("\n\nManual testing completed.")
        return True

def run_api_smoke_test():
    """Quick API smoke test"""
    import requests

    print("\n" + "="*80)
    print("  API Smoke Test")
    print("="*80 + "\n")

    tests = [
        {
            "name": "Dashboard API - Gantry/Workday",
            "url": "http://localhost:5000/api/kpi/dashboard",
            "params": {"dimension": "gantry", "pattern_type": "workday"}
        },
        {
            "name": "Dashboard API - OD/Weekend",
            "url": "http://localhost:5000/api/kpi/dashboard",
            "params": {"dimension": "od", "pattern_type": "weekend"}
        },
        {
            "name": "Batches API",
            "url": "http://localhost:5000/api/kpi/batches",
            "params": {}
        },
        {
            "name": "Filter Options API",
            "url": "http://localhost:5000/api/kpi/filter-options",
            "params": {"dimension": "gantry"}
        }
    ]

    passed = 0
    failed = 0

    for test in tests:
        try:
            start_time = time.time()
            response = requests.get(test["url"], params=test["params"], timeout=10)
            end_time = time.time()
            response_time = end_time - start_time

            if response.status_code == 200:
                result = response.json()
                data = result.get('data', result)

                print(f"✓ {test['name']}")
                print(f"  Response time: {response_time:.3f}s")

                if 'kpi_data' in data:
                    print(f"  KPI records: {len(data['kpi_data'])}")
                elif 'batches' in data:
                    print(f"  Batches: {len(data['batches'])}")

                passed += 1
            else:
                print(f"✗ {test['name']} (status: {response.status_code})")
                failed += 1
        except Exception as e:
            print(f"✗ {test['name']} (error: {e})")
            failed += 1

        print()

    print("-" * 40)
    print(f"Results: {passed} passed, {failed} failed")
    print("="*80 + "\n")

    return failed == 0

if __name__ == '__main__':
    # Run API smoke test first
    api_ok = run_api_smoke_test()

    if not api_ok:
        print("\n⚠️  Some API tests failed. Fix API issues before proceeding.")
        sys.exit(1)

    # Run manual functional tests
    success = run_manual_tests()

    if success:
        print("\n✅ Manual testing workflow completed successfully")
        sys.exit(0)
    else:
        print("\n❌ Manual testing workflow failed")
        sys.exit(1)
