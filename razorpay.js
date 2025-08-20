export const razorpay = {
  loadScript: () => {
    return new Promise((resolve) => {
      const script = document.createElement('script')
      script.src = 'https://checkout.razorpay.com/v1/checkout.js'
      script.onload = () => resolve(true)
      script.onerror = () => resolve(false)
      document.body.appendChild(script)
    })
  },

  createOrder: async (amount, currency = 'INR') => {
    // In a real application, this would be an API call to your secure backend
    // which then calls Razorpay's order creation API.
    // For this frontend-only demo, we simulate it.
    console.warn("Simulating order creation on the client. In production, this must be a backend call.");
    return {
      data: {
        id: 'order_' + Date.now(),
        amount: amount * 100, // Razorpay expects amount in paise
        currency
      },
      error: null
    }
  },

  initiatePayment: async (orderData, userEmail, onSuccess, onFailure) => {
    const isLoaded = await razorpay.loadScript()
    
    if (!isLoaded) {
      alert('Razorpay SDK failed to load. Please check your internet connection.')
      return
    }

    const options = {
      key: import.meta.env.VITE_RAZORPAY_KEY_ID,
      amount: orderData.amount,
      currency: orderData.currency,
      name: 'Skill Friend',
      description: 'Pro Learner Subscription',
      order_id: orderData.id,
      prefill: {
        email: userEmail
      },
      theme: {
        color: '#6366f1'
      },
      handler: function (response) {
        // This function is called on successful payment
        onSuccess({
          razorpay_payment_id: response.razorpay_payment_id,
          razorpay_order_id: response.razorpay_order_id,
          razorpay_signature: response.razorpay_signature
        })
      },
      modal: {
        ondismiss: function() {
          // This function is called when the modal is closed
          onFailure('Payment cancelled by user')
        }
      }
    }

    const rzp = new window.Razorpay(options)
    rzp.open()
  }
}
