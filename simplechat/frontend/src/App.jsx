// frontend/src/App.jsx
import React, { useState, useEffect, useRef } from 'react';
import { Amplify } from 'aws-amplify';
import { fetchAuthSession } from 'aws-amplify/auth';
import { Authenticator } from '@aws-amplify/ui-react';
import '@aws-amplify/ui-react/styles.css';
import axios from 'axios';
import './App.css';

// कॉन्फ़िगरेशन लोड करें।
const loadConfig = () => {
  // window ऑब्जेक्ट से कॉन्फ़िगरेशन पढ़ें।
  if (window.REACT_APP_CONFIG) {
    return {
      apiEndpoint: window.REACT_APP_CONFIG.apiEndpoint,
      userPoolId: window.REACT_APP_CONFIG.userPoolId,
      userPoolClientId: window.REACT_APP_CONFIG.userPoolClientId,
      region: window.REACT_APP_CONFIG.region,
    };
  }

  // लोकल डेवलपमेंट के लिए frontend/.env.local में VITE_ वैरिएबल सेट करें।
  return {
    apiEndpoint: import.meta.env.VITE_API_ENDPOINT || 'YOUR_API_ENDPOINT',
    userPoolId: import.meta.env.VITE_USER_POOL_ID || 'YOUR_USER_POOL_ID',
    userPoolClientId: import.meta.env.VITE_USER_POOL_CLIENT_ID || 'YOUR_USER_POOL_CLIENT_ID',
    region: import.meta.env.VITE_REGION || 'us-east-1',
  };
};

// कॉन्फ़िगरेशन पढ़ें।
const config = loadConfig();

// Amplify कॉन्फ़िगर करें। रीजन userPoolId में शामिल है।
Amplify.configure({
  Auth: {
    Cognito: {
      userPoolId: config.userPoolId,
      userPoolClientId: config.userPoolClientId,
      loginWith: { email: true },
    },
  },
});

// ChatInterface कंपोनेंट परिभाषित करें।
function ChatInterface({ signOut, user }) {
  const [messages, setMessages] = useState([]);
  const [input, setInput] = useState('');
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState(null);
  const messagesEndRef = useRef(null);

  // नए मैसेज जुड़ने पर अपने आप स्क्रॉल करें।
  useEffect(() => {
    scrollToBottom();
  }, [messages]);

  const scrollToBottom = () => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
  };

  // चैट मैसेज भेजें।
  const handleSubmit = async (e) => {
    e.preventDefault();
    if (!input.trim()) return;

    const userMessage = input;
    setInput('');
    setMessages(prev => [...prev, { role: 'user', content: userMessage }]);
    setLoading(true);
    setError(null);

    try {
      // ऑथेंटिकेशन टोकन लें।
      const { tokens } = await fetchAuthSession();
      const idToken = tokens?.idToken?.toString();
      if (!idToken) {
        throw new Error('सत्र समाप्त हो गया। फिर साइन इन करें।');
      }

      const response = await axios.post(config.apiEndpoint, {
        message: userMessage,
        conversationHistory: messages
      }, {
        headers: {
          'Authorization': idToken,
          'Content-Type': 'application/json'
        }
      });

      if (response.data.success) {
        setMessages(prev => [...prev, { role: 'assistant', content: response.data.response }]);
      } else {
        setError('जवाब नहीं मिल सका');
      }
    } catch (err) {
      console.error("API Error:", err);
      setError(`एक त्रुटि हुई: ${err.message}`);
    } finally {
      setLoading(false);
    }
  };

  // बातचीत मिटाएँ
  const clearConversation = () => {
    setMessages([]);
  };

  return (
    <div className="App">
      <header className="App-header">
        <h1>Bedrock चैटबॉट</h1>
        <div className="header-buttons">
          <button className="clear-button" onClick={clearConversation}>
            बातचीत मिटाएँ
          </button>
          <button className="logout-button" onClick={signOut}>
            साइन आउट ({user?.signInDetails?.loginId ?? user?.username})
          </button>
        </div>
      </header>

      <main className="chat-container">
        <div className="messages-container">
          {messages.length === 0 ? (
            <div className="welcome-message">
              <h2>Bedrock चैटबॉट में आपका स्वागत है</h2>
              <p>शुरू करने के लिए सवाल पूछें।</p>
            </div>
          ) : (
            messages.map((msg, index) => (
              <div key={index} className={`message ${msg.role}`}>
                <div className="message-content">
                  {msg.content.split('\n').map((line, i) => (
                    <p key={i}>{line}</p>
                  ))}
                </div>
              </div>
            ))
          )}

          {loading && (
            <div className="message assistant loading">
              <div className="typing-indicator">
                <span></span>
                <span></span>
                <span></span>
              </div>
            </div>
          )}

          {error && (
            <div className="error-message">
              {error}
            </div>
          )}

          <div ref={messagesEndRef} />
        </div>

        <form onSubmit={handleSubmit} className="input-form">
          <textarea
            value={input}
            onChange={(e) => setInput(e.target.value)}
            placeholder="संदेश लिखें…"
            disabled={loading}
            onKeyDown={(e) => {
              if (e.key === 'Enter' && !e.shiftKey) {
                e.preventDefault();
                handleSubmit(e);
              }
            }}
          />
          <button type="submit" disabled={loading || !input.trim()}>
            भेजें
          </button>
        </form>
      </main>

      <footer>
        <p>Powered by Amazon Bedrock</p>
      </footer>
    </div>
  );
}

function App() {
  return (
    // Cognito में सेल्फ़-साइन-अप बंद है, इसलिए Create Account टैब छिपाएँ।
    // सिर्फ़ terraform.tfvars की allowed_emails सूची में मौजूद पते साइन-इन कर सकते हैं।
    <Authenticator hideSignUp>
      {({ signOut, user }) => (
        <ChatInterface signOut={signOut} user={user} />
      )}
    </Authenticator>
  );
}

export default App;
